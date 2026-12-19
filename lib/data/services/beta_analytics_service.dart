import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../local/local_store.dart';
import '../models/beta_analytics_models.dart';
import '../remote/supabase_service.dart';

/// Privacy-first, offline-buffered beta analytics & tester feedback service.
///
/// - Never blocks or crashes core ChemBuddy features when offline.
/// - Strips sensitive keys (passwords, tokens, PDF text, personal answers).
/// - Respects user analytics opt-out preference.
/// - Enforces admin-only access on [loadAdminSnapshot].
class BetaAnalyticsService {
  BetaAnalyticsService._();
  static final instance = BetaAnalyticsService._();

  final _uuid = const Uuid();
  String? _sessionId;
  DateTime? _sessionStartedAt;
  final Map<String, DateTime> _dedupCache = {};

  static const _blockedKeys = {
    'password',
    'token',
    'access_token',
    'refresh_token',
    'pdf_text',
    'content',
    'answer',
    'note_body',
    'secret',
  };

  String get _platform {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.windows => 'windows',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.linux => 'linux',
      TargetPlatform.fuchsia => 'fuchsia',
    };
  }

  bool get isAnalyticsEnabled {
    try {
      final raw = LocalStore().settings.get('beta_analytics_enabled');
      if (raw is bool) return raw;
      return true;
    } catch (_) {
      return true;
    }
  }

  Future<void> setAnalyticsEnabled(bool enabled) async {
    try {
      await LocalStore().settings.put('beta_analytics_enabled', enabled);
    } catch (_) {}
  }

  /// Stable random anonymous installation ID stored locally on this device.
  Future<String> getOrCreateInstallationId() async {
    try {
      final box = LocalStore().settings;
      final existing = box.get('installation_id');
      if (existing is String && existing.isNotEmpty) return existing;
      final created = _uuid.v4();
      await box.put('installation_id', created);
      return created;
    } catch (_) {
      return _uuid.v4();
    }
  }

  /// Called once on app boot: fires `app_first_opened` (only on very first launch)
  /// and `app_session_started`.
  Future<void> startSession() async {
    if (!isAnalyticsEnabled) return;
    try {
      final box = LocalStore().settings;
      final installId = await getOrCreateInstallationId();
      _sessionId = _uuid.v4();
      _sessionStartedAt = DateTime.now();

      final alreadyOpened = box.get('first_open_recorded') == true;
      if (!alreadyOpened) {
        await box.put('first_open_recorded', true);
        await track(
          'app_first_opened',
          feature: 'general',
          metadata: {'install_id_prefix': installId.substring(0, 8)},
        );
      }
      await track('app_session_started', feature: 'general');
      await flushPending();
    } catch (_) {}
  }

  Future<void> endSession({bool backgrounded = false}) async {
    if (!isAnalyticsEnabled || _sessionStartedAt == null) return;
    try {
      final dur = DateTime.now().difference(_sessionStartedAt!).inSeconds;
      await track(
        backgrounded ? 'app_backgrounded' : 'app_session_ended',
        feature: 'general',
        metadata: {'duration_seconds': dur.clamp(0, 86400)},
      );
      await flushPending();
    } catch (_) {}
  }

  /// Records a non-sensitive product analytics event cleanly with deduplication.
  Future<void> track(
    String eventName, {
    String feature = 'general',
    Map<String, dynamic> metadata = const {},
  }) async {
    if (!isAnalyticsEnabled) return;
    try {
      final dedupKey = '$eventName:$feature';
      final last = _dedupCache[dedupKey];
      final now = DateTime.now();
      if (last != null && now.difference(last).inMilliseconds < 900) {
        return;
      }
      _dedupCache[dedupKey] = now;

      final installId = await getOrCreateInstallationId();
      final cleanMeta = <String, dynamic>{};
      for (final entry in metadata.entries) {
        if (_blockedKeys.contains(entry.key.toLowerCase())) continue;
        final v = entry.value;
        if (v is String) {
          cleanMeta[entry.key] = v.length > 100 ? v.substring(0, 100) : v;
        } else if (v is num || v is bool) {
          cleanMeta[entry.key] = v;
        }
      }

      final record = AnalyticsEventRecord(
        id: _uuid.v4(),
        installationId: installId,
        userId: SupabaseService.instance.userId,
        sessionId: _sessionId,
        eventName: eventName,
        featureName: feature,
        appVersion: AppVersionConfig.versionName,
        platform: _platform,
        metadata: cleanMeta,
        createdAt: now,
        synced: false,
      );

      final store = LocalStore();
      await store.put(store.analyticsEvents, record.id, record.toJson());

      // Cap local buffer cleanly at 800 events to keep storage tiny
      if (store.analyticsEvents.length > 800) {
        final oldestKey = store.analyticsEvents.keys.first;
        await store.analyticsEvents.delete(oldestKey);
      }
    } catch (_) {
      // Analytics must never crash or interrupt user workflows
    }
  }

  /// Flushes unsynced local events in a single batch to Supabase Edge Function.
  Future<void> flushPending() async {
    if (!isAnalyticsEnabled || !SupabaseService.instance.configured) return;
    try {
      final store = LocalStore();
      final unsynced = store
          .all(store.analyticsEvents)
          .map(AnalyticsEventRecord.fromJson)
          .where((e) => !e.synced)
          .take(40)
          .toList();
      if (unsynced.isEmpty) return;

      final installId = await getOrCreateInstallationId();
      await SupabaseService.instance.invokeFunction(
        'ingest-analytics',
        {
          'installation_id': installId,
          'app_version': AppVersionConfig.versionName,
          'build_number': AppVersionConfig.buildNumber,
          'platform': _platform,
          'events': unsynced.map((e) => e.toJson()).toList(),
        },
        timeout: const Duration(seconds: 12),
        maxRetries: 0,
      );

      for (final e in unsynced) {
        await store.put(
          store.analyticsEvents,
          e.id,
          e.copyWith(synced: true).toJson(),
        );
      }
    } catch (_) {
      // Silent retry on next flush
    }
  }

  /// Submits beta tester feedback (persisted locally + synced to Supabase if online).
  Future<BetaFeedbackItem> submitFeedback({
    required FeedbackCategory category,
    required String title,
    required String message,
    String displayName = 'Beta Tester',
  }) async {
    final installId = await getOrCreateInstallationId();
    final item = BetaFeedbackItem(
      id: _uuid.v4(),
      installationId: installId,
      userId: SupabaseService.instance.userId,
      displayName: displayName.trim().isEmpty ? 'Beta Tester' : displayName.trim(),
      category: category,
      title: title.trim(),
      message: message.trim(),
      appVersion: AppVersionConfig.versionName,
      platform: _platform,
      createdAt: DateTime.now(),
    );
    final store = LocalStore();
    await store.put(store.betaFeedback, item.id, item.toJson());
    try {
      if (SupabaseService.instance.configured &&
          SupabaseService.instance.userId != null) {
        await SupabaseService.instance.upsert('user_feedback', item.toJson());
      }
    } catch (_) {}
    await track('feedback_submitted', feature: 'feedback');
    return item;
  }

  Future<void> updateFeedbackStatus({
    required BetaFeedbackItem item,
    required FeedbackStatus status,
    String? adminNotes,
  }) async {
    final updated = item.copyWith(
      status: status,
      adminNotes: adminNotes ?? item.adminNotes,
      updatedAt: DateTime.now(),
    );
    final store = LocalStore();
    await store.put(store.betaFeedback, updated.id, updated.toJson());
    try {
      if (SupabaseService.instance.configured &&
          SupabaseService.instance.userId != null) {
        await SupabaseService.instance.upsert(
          'user_feedback',
          updated.toJson(),
        );
      }
    } catch (_) {}
  }

  /// Loads real aggregated analytics strictly for verified administrators.
  Future<AdminAnalyticsSnapshot> loadAdminSnapshot({
    required bool isAdmin,
    int rangeDays = 30,
    DateTime? nowOverride,
  }) async {
    if (!isAdmin) {
      throw StateError(
        'Access denied: Administrator privileges are required to view ChemBuddy Analytics.',
      );
    }

    final now = nowOverride ?? DateTime.now();
    final cutoff = now.subtract(Duration(days: rangeDays));
    final store = LocalStore();

    // Load local buffered events & feedback first
    final eventsById = <String, AnalyticsEventRecord>{};
    for (final raw in store.all(store.analyticsEvents)) {
      final ev = AnalyticsEventRecord.fromJson(raw);
      eventsById[ev.id] = ev;
    }
    final feedbackById = <String, BetaFeedbackItem>{};
    for (final raw in store.all(store.betaFeedback)) {
      final fb = BetaFeedbackItem.fromJson(raw);
      feedbackById[fb.id] = fb;
    }

    var cloudConnected = false;
    var registeredUsers = 0;

    // Fetch real Supabase rows when admin is authenticated
    if (SupabaseService.instance.configured &&
        SupabaseService.instance.client != null &&
        SupabaseService.instance.userId != null) {
      try {
        final client = SupabaseService.instance.client!;
        final remoteEvents = await client
            .from('analytics_events')
            .select()
            .gte('created_at', cutoff.toIso8601String())
            .order('created_at', ascending: false)
            .limit(2000);
        for (final row in (remoteEvents as List).whereType<Map>()) {
          final ev = AnalyticsEventRecord.fromJson(
            Map<String, dynamic>.from(row),
          );
          eventsById[ev.id] = ev;
        }

        final remoteFeedback = await client
            .from('user_feedback')
            .select()
            .order('created_at', ascending: false)
            .limit(200);
        for (final row in (remoteFeedback as List).whereType<Map>()) {
          final fb = BetaFeedbackItem.fromJson(Map<String, dynamic>.from(row));
          feedbackById[fb.id] = fb;
        }

        final profiles = await client.from('profiles').select('id');
        registeredUsers = (profiles as List).length;
        cloudConnected = true;
      } catch (_) {
        cloudConnected = false;
      }
    }

    final allEvents = eventsById.values.toList();
    final rangeEvents = allEvents
        .where((e) => !e.createdAt.isBefore(cutoff))
        .toList();

    String actorKey(AnalyticsEventRecord e) =>
        (e.userId != null && e.userId!.isNotEmpty)
        ? 'u:${e.userId}'
        : 'i:${e.installationId}';

    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = now.subtract(const Duration(days: 7));
    final monthStart = now.subtract(const Duration(days: 30));

    final allActors = <String>{};
    final firstOpenInstalls = <String>{};
    final todayActors = <String>{};
    final weekActors = <String>{};
    final monthActors = <String>{};
    final sessionIds = <String>{};
    final sessionDurations = <int>[];
    final versionCounts = <String, Set<String>>{};
    var errorCount = 0;

    final featureActors = <String, Set<String>>{};
    final featureInteractions = <String, int>{};
    final featureOpens = <String, int>{};

    // Per-actor activity tracking for retention & user table
    final actorFirstSeen = <String, DateTime>{};
    final actorLastSeen = <String, DateTime>{};
    final actorDays = <String, Set<int>>{};
    final actorSessions = <String, Set<String>>{};
    final actorEventsCount = <String, int>{};
    final actorFeatureCounts = <String, Map<String, int>>{};
    final actorVersion = <String, String>{};

    for (final e in allEvents) {
      final actor = actorKey(e);
      allActors.add(actor);
      if (e.eventName == 'app_first_opened') {
        firstOpenInstalls.add(e.installationId);
      }
      if (!e.createdAt.isBefore(todayStart)) todayActors.add(actor);
      if (!e.createdAt.isBefore(weekStart)) weekActors.add(actor);
      if (!e.createdAt.isBefore(monthStart)) monthActors.add(actor);

      final prevFirst = actorFirstSeen[actor];
      if (prevFirst == null || e.createdAt.isBefore(prevFirst)) {
        actorFirstSeen[actor] = e.createdAt;
      }
      final prevLast = actorLastSeen[actor];
      if (prevLast == null || e.createdAt.isAfter(prevLast)) {
        actorLastSeen[actor] = e.createdAt;
        actorVersion[actor] = e.appVersion;
      }
      final dayEpoch = DateTime(
        e.createdAt.year,
        e.createdAt.month,
        e.createdAt.day,
      ).millisecondsSinceEpoch;
      actorDays.putIfAbsent(actor, () => {}).add(dayEpoch);
    }

    for (final e in rangeEvents) {
      final actor = actorKey(e);
      if (e.sessionId != null && e.sessionId!.isNotEmpty) {
        sessionIds.add(e.sessionId!);
        actorSessions.putIfAbsent(actor, () => {}).add(e.sessionId!);
      }
      final dur = e.metadata['duration_seconds'];
      if (dur is num && dur > 0) {
        sessionDurations.add(dur.toInt());
      }
      if (e.eventName.contains('error') || e.eventName.contains('failed')) {
        errorCount++;
      }
      versionCounts.putIfAbsent(e.appVersion, () => {}).add(actor);
      actorEventsCount[actor] = (actorEventsCount[actor] ?? 0) + 1;

      if (e.featureName != 'general') {
        featureActors.putIfAbsent(e.featureName, () => {}).add(actor);
        featureInteractions[e.featureName] =
            (featureInteractions[e.featureName] ?? 0) + 1;
        if (e.eventName.contains('opened') || e.eventName.contains('viewed')) {
          featureOpens[e.featureName] = (featureOpens[e.featureName] ?? 0) + 1;
        }
        final map = actorFeatureCounts.putIfAbsent(actor, () => {});
        map[e.featureName] = (map[e.featureName] ?? 0) + 1;
      }
    }

    final totalActorsDenom = allActors.isEmpty ? 1 : allActors.length;
    final featureRankings = featureInteractions.entries.map((entry) {
      final users = featureActors[entry.key]?.length ?? 0;
      return FeatureUsageRank(
        featureName: entry.key,
        activeUsers: users,
        interactions: entry.value,
        opens: featureOpens[entry.key] ?? entry.value,
        adoptionPercent: (users / totalActorsDenom) * 100.0,
      );
    }).toList()..sort((a, b) => b.interactions.compareTo(a.interactions));

    // Retention calculation: % of cohort seen on day 0 who returned >= day N
    double calcRetention(int targetDay) {
      var eligible = 0;
      var retained = 0;
      for (final entry in actorFirstSeen.entries) {
        final ageDays = now.difference(entry.value).inDays;
        if (ageDays < targetDay) continue;
        eligible++;
        final firstDay = DateTime(
          entry.value.year,
          entry.value.month,
          entry.value.day,
        );
        final days = actorDays[entry.key] ?? const <int>{};
        final returned = days.any((ms) {
          final d = DateTime.fromMillisecondsSinceEpoch(ms);
          return d.difference(firstDay).inDays >= targetDay;
        });
        if (returned) retained++;
      }
      return eligible == 0 ? 0.0 : (retained / eligible) * 100.0;
    }

    // 7-day DAU trend
    final dailyTrend = <DailyActivePoint>[];
    for (var i = 6; i >= 0; i--) {
      final day = todayStart.subtract(Duration(days: i));
      final nextDay = day.add(const Duration(days: 1));
      final dayActors = <String>{};
      var evCount = 0;
      for (final e in allEvents) {
        if (!e.createdAt.isBefore(day) && e.createdAt.isBefore(nextDay)) {
          dayActors.add(actorKey(e));
          evCount++;
        }
      }
      dailyTrend.add(
        DailyActivePoint(
          label: DateFormat.E().format(day),
          activeUsers: dayActors.length,
          events: evCount,
        ),
      );
    }

    // Funnels
    int actorsWith(bool Function(AnalyticsEventRecord e) test) =>
        allEvents.where(test).map(actorKey).toSet().length;

    List<FunnelStep> buildFunnel(List<(String, int)> raw) {
      final base = raw.isEmpty || raw.first.$2 == 0 ? 1 : raw.first.$2;
      return raw
          .map(
            (r) => FunnelStep(
              label: r.$1,
              users: r.$2,
              conversionPercent: (r.$2 / base) * 100.0,
            ),
          )
          .toList();
    }

    final appFunnel = buildFunnel([
      ('First App Open', actorsWith((e) => e.eventName == 'app_first_opened')),
      (
        'Registered / Signed In',
        actorsWith(
          (e) =>
              e.eventName == 'user_registered' ||
              e.eventName == 'user_logged_in',
        ),
      ),
      ('PDF Viewer Used', actorsWith((e) => e.featureName == 'pdf_viewer')),
      ('Flashcards Used', actorsWith((e) => e.featureName == 'flashcards')),
      (
        'Exam Intelligence',
        actorsWith((e) => e.featureName == 'exam_intelligence'),
      ),
    ]);

    final examFunnel = buildFunnel([
      (
        'Project Created',
        actorsWith((e) => e.eventName == 'exam_project_created'),
      ),
      (
        'Docs Uploaded',
        actorsWith((e) => e.eventName == 'exam_document_uploaded'),
      ),
      (
        'Papers Generated',
        actorsWith((e) => e.eventName == 'predicted_papers_generated'),
      ),
      (
        'PDF Downloaded',
        actorsWith((e) => e.eventName == 'predicted_paper_downloaded'),
      ),
    ]);

    // Pseudonymous user activity table
    final userRows = actorLastSeen.entries.map((entry) {
      final actor = entry.key;
      final featMap = actorFeatureCounts[actor] ?? const {};
      String topFeat = 'General';
      var best = 0;
      for (final f in featMap.entries) {
        if (f.value > best) {
          best = f.value;
          topFeat = f.key;
        }
      }
      final isAuth = actor.startsWith('u:');
      final shortId = actor.length > 10 ? actor.substring(0, 10) : actor;
      return UserActivityRow(
        pseudoId: shortId,
        displayName: isAuth ? 'Registered ($shortId)' : 'Guest ($shortId)',
        appVersion: actorVersion[actor] ?? AppVersionConfig.versionName,
        sessions: actorSessions[actor]?.length ?? 1,
        interactions: actorEventsCount[actor] ?? 0,
        topFeature: topFeat,
        lastActiveAt: entry.value,
        firstSeenAt: actorFirstSeen[actor] ?? entry.value,
        accountStatus: isAuth ? 'Registered' : 'Anonymous Beta',
      );
    }).toList()..sort((a, b) => b.lastActiveAt.compareTo(a.lastActiveAt));

    final avgDur = sessionDurations.isEmpty
        ? 0
        : (sessionDurations.reduce((a, b) => a + b) / sessionDurations.length)
              .round();

    final feedbackList = feedbackById.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return AdminAnalyticsSnapshot(
      generatedAt: now,
      rangeDays: rangeDays,
      isCloudConnected: cloudConnected,
      totalRegisteredUsers: registeredUsers > 0
          ? registeredUsers
          : allActors.where((a) => a.startsWith('u:')).length,
      firstAppOpens: firstOpenInstalls.length,
      activeToday: todayActors.length,
      activeWeekly: weekActors.length,
      activeMonthly: monthActors.length,
      totalSessions: sessionIds.length,
      avgSessionSeconds: avgDur,
      errorCount: errorCount,
      day1RetentionPercent: calcRetention(1),
      day7RetentionPercent: calcRetention(7),
      day30RetentionPercent: calcRetention(30),
      featureRankings: featureRankings,
      versionDistribution: versionCounts.map((k, v) => MapEntry(k, v.length)),
      dailyTrend: dailyTrend,
      appFunnel: appFunnel,
      examFunnel: examFunnel,
      userActivity: userRows,
      feedbackItems: feedbackList,
    );
  }
}
