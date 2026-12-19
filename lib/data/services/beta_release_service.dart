import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../local/local_store.dart';
import '../models/beta_analytics_models.dart';
import '../models/beta_release_models.dart';
import '../remote/supabase_service.dart';
import 'beta_analytics_service.dart';

/// Supabase-backed APK Release Manager, Remote Version Control & WhatsApp
/// Beta Distribution Service (zero Firebase dependencies).
class BetaReleaseService {
  BetaReleaseService._();
  static final instance = BetaReleaseService._();

  static const String storageBucket = 'app-releases';
  static const String _policySettingsKey = 'remote_version_policy_cache';
  final _uuid = const Uuid();

  /// Validates an uploaded APK binary before allowing draft creation or publishing.
  ApkValidationResult validateApkBytes(
    Uint8List bytes, {
    required String filename,
    int minBytes = 1024,
  }) {
    if (!filename.toLowerCase().endsWith('.apk')) {
      return ApkValidationResult(
        isValid: false,
        sha256Checksum: '',
        sizeBytes: bytes.length,
        errorMessage: 'Only .apk Android package files are allowed.',
      );
    }
    if (bytes.length < minBytes) {
      return ApkValidationResult(
        isValid: false,
        sha256Checksum: '',
        sizeBytes: bytes.length,
        errorMessage: 'APK file is too small or empty (${bytes.length} bytes).',
      );
    }
    if (bytes.length > 150 * 1024 * 1024) {
      return ApkValidationResult(
        isValid: false,
        sha256Checksum: '',
        sizeBytes: bytes.length,
        errorMessage: 'APK exceeds the 150 MB Supabase storage limit.',
      );
    }
    // Check ZIP/APK magic header (PK\x03\x04)
    if (bytes.length < 4 ||
        bytes[0] != 0x50 ||
        bytes[1] != 0x4B ||
        bytes[2] != 0x03 ||
        bytes[3] != 0x04) {
      return ApkValidationResult(
        isValid: false,
        sha256Checksum: '',
        sizeBytes: bytes.length,
        errorMessage: 'Corrupted or invalid APK archive header.',
      );
    }
    // Check for AndroidManifest.xml inside the ZIP directory entries
    final asciiProbe = latin1.decode(bytes, allowInvalid: true);
    if (!asciiProbe.contains('AndroidManifest.xml')) {
      return ApkValidationResult(
        isValid: false,
        sha256Checksum: '',
        sizeBytes: bytes.length,
        errorMessage:
            'Missing AndroidManifest.xml — this file is not a valid Android APK.',
      );
    }
    final digest = sha256.convert(bytes).toString();
    return ApkValidationResult(
      isValid: true,
      sha256Checksum: digest,
      sizeBytes: bytes.length,
    );
  }

  /// Uploads a validated APK as a DRAFT release (never auto-publishes without admin action).
  Future<AppReleaseRecord> uploadDraftRelease({
    required bool isAdmin,
    required Uint8List apkBytes,
    required String filename,
    required String versionName,
    required int versionCode,
    required String releaseNotes,
    AppReleaseChannel channel = AppReleaseChannel.beta,
    int minBytesForValidation = 1024,
  }) async {
    if (!isAdmin) {
      throw StateError('Only verified administrators can upload APK releases.');
    }
    final validation = validateApkBytes(
      apkBytes,
      filename: filename,
      minBytes: minBytesForValidation,
    );
    if (!validation.isValid) {
      throw FormatException(validation.errorMessage ?? 'Invalid APK file.');
    }

    final safeVersion = versionName.trim().replaceAll(
      RegExp(r'[^a-zA-Z0-9\.\-_]'),
      '',
    );
    final safeFile = 'ChemBuddy-v$safeVersion.apk';
    final storagePath = 'releases/android/v$safeVersion/$safeFile';

    final record = AppReleaseRecord(
      id: _uuid.v4(),
      versionName: versionName.trim(),
      versionCode: versionCode,
      channel: channel,
      status: AppReleaseStatus.draft,
      storagePath: storagePath,
      apkFilename: safeFile,
      apkSizeBytes: validation.sizeBytes,
      sha256Checksum: validation.sha256Checksum,
      releaseNotes: releaseNotes.trim(),
      createdAt: DateTime.now(),
    );

    // Upload to private Supabase Storage bucket if online & configured
    final client = SupabaseService.instance.client;
    if (SupabaseService.instance.configured &&
        client != null &&
        SupabaseService.instance.userId != null) {
      try {
        await client.storage.from(storageBucket).uploadBinary(
          storagePath,
          apkBytes,
          fileOptions: const FileOptions(
            contentType: 'application/vnd.android.package-archive',
            upsert: true,
          ),
        );
        await client.from('app_releases').upsert(record.toJson());
      } catch (_) {
        // Keep local record cleanly so offline testing/preview still works
      }
    }

    final store = LocalStore();
    await store.put(store.appReleases, record.id, record.toJson());
    return record;
  }

  /// Explicit administrator publish action: publishes [releaseId], archives older
  /// published releases in the same channel, and updates the latest version policy.
  Future<AppReleaseRecord> publishRelease({
    required bool isAdmin,
    required String releaseId,
    bool makeMandatory = false,
  }) async {
    if (!isAdmin) {
      throw StateError('Only verified administrators can publish releases.');
    }
    final store = LocalStore();
    final raw = store.appReleases.get(releaseId);
    if (raw is! Map) {
      throw StateError('Release $releaseId not found.');
    }
    final target = AppReleaseRecord.fromJson(Map<String, dynamic>.from(raw));
    final published = target.copyWith(
      status: AppReleaseStatus.published,
      publishedAt: DateTime.now(),
    );

    // Archive previously published releases in the same channel
    for (final existing in listReleases(isAdmin: true)) {
      if (existing.id != published.id &&
          existing.channel == published.channel &&
          existing.status == AppReleaseStatus.published) {
        final archived = existing.copyWith(status: AppReleaseStatus.archived);
        await store.put(store.appReleases, archived.id, archived.toJson());
        await _syncReleaseRow(archived);
      }
    }

    await store.put(store.appReleases, published.id, published.toJson());
    await _syncReleaseRow(published);

    final currentPolicy = await fetchVersionPolicy();
    final nextPolicy = currentPolicy.copyWith(
      latestVersionName: published.versionName,
      latestVersionCode: published.versionCode,
      minSupportedVersionName: makeMandatory
          ? published.versionName
          : currentPolicy.minSupportedVersionName,
      minSupportedVersionCode: makeMandatory
          ? published.versionCode
          : currentPolicy.minSupportedVersionCode,
      mandatoryUpdate: makeMandatory ? true : currentPolicy.mandatoryUpdate,
      channel: published.channel,
      releaseNotes: published.releaseNotes,
      updatedAt: DateTime.now(),
    );
    await updateVersionPolicy(isAdmin: true, policy: nextPolicy);
    return published;
  }

  Future<AppReleaseRecord> archiveRelease({
    required bool isAdmin,
    required String releaseId,
  }) async {
    if (!isAdmin) {
      throw StateError('Only verified administrators can archive releases.');
    }
    final store = LocalStore();
    final raw = store.appReleases.get(releaseId);
    if (raw is! Map) throw StateError('Release $releaseId not found.');
    final updated = AppReleaseRecord.fromJson(
      Map<String, dynamic>.from(raw),
    ).copyWith(status: AppReleaseStatus.archived);
    await store.put(store.appReleases, updated.id, updated.toJson());
    await _syncReleaseRow(updated);
    return updated;
  }

  Future<void> _syncReleaseRow(AppReleaseRecord record) async {
    try {
      final client = SupabaseService.instance.client;
      if (SupabaseService.instance.configured &&
          client != null &&
          SupabaseService.instance.userId != null) {
        await client.from('app_releases').upsert(record.toJson());
      }
    } catch (_) {}
  }

  List<AppReleaseRecord> listReleases({required bool isAdmin}) {
    final store = LocalStore();
    final list = store
        .all(store.appReleases)
        .map(AppReleaseRecord.fromJson)
        .where((r) => isAdmin || r.status == AppReleaseStatus.published)
        .toList();
    list.sort((a, b) => b.versionCode.compareTo(a.versionCode));
    return list;
  }

  Future<AppReleaseRecord?> fetchLatestPublishedRelease() async {
    try {
      final client = SupabaseService.instance.client;
      if (SupabaseService.instance.configured && client != null) {
        final row = await client
            .from('app_releases')
            .select()
            .eq('status', 'published')
            .order('version_code', ascending: false)
            .limit(1)
            .maybeSingle();
        if (row != null) {
          final rec = AppReleaseRecord.fromJson(Map<String, dynamic>.from(row));
          await LocalStore().put(LocalStore().appReleases, rec.id, rec.toJson());
          return rec;
        }
      }
    } catch (_) {}

    final published = listReleases(isAdmin: false);
    return published.isNotEmpty ? published.first : null;
  }

  /// Tracks a download request separately from verified first app launches and
  /// requests a short-lived signed download URL from Supabase Edge Function.
  Future<({String? signedUrl, String? error})> requestSignedDownloadUrl({
    String? releaseId,
  }) async {
    await BetaAnalyticsService.instance.track(
      'beta_apk_download_requested',
      feature: 'beta_distribution',
      metadata: {'release_id': releaseId ?? 'latest'},
    );

    // Increment local download counter for offline/local visibility
    final target = releaseId != null
        ? listReleases(isAdmin: true).where((r) => r.id == releaseId).firstOrNull
        : listReleases(isAdmin: false).firstOrNull;
    if (target != null) {
      final bumped = target.copyWith(
        downloadRequestsCount: target.downloadRequestsCount + 1,
      );
      await LocalStore().put(LocalStore().appReleases, bumped.id, bumped.toJson());
    }

    try {
      if (SupabaseService.instance.configured) {
        final res = await SupabaseService.instance.invokeFunction(
          'beta-release-download',
          {'action': 'download', 'release_id': releaseId},
          timeout: const Duration(seconds: 15),
          maxRetries: 1,
        );
        if (res is Map && res['signed_url'] is String) {
          return (signedUrl: res['signed_url'] as String, error: null);
        }
      }
    } catch (_) {}

    return (
      signedUrl: null,
      error:
          'Cloud signed download URL unavailable right now. Ensure the APK is uploaded to Supabase app-releases or download directly from the shared release file.',
    );
  }

  // --- Remote Version Control ---

  Future<RemoteVersionPolicy> fetchVersionPolicy() async {
    try {
      final client = SupabaseService.instance.client;
      if (SupabaseService.instance.configured && client != null) {
        final row = await client
            .from('remote_version_policy')
            .select()
            .eq('id', 'android')
            .maybeSingle();
        if (row != null) {
          final policy = RemoteVersionPolicy.fromJson(
            Map<String, dynamic>.from(row),
          );
          await LocalStore().settings.put(_policySettingsKey, policy.toJson());
          return policy;
        }
      }
    } catch (_) {}

    final cached = LocalStore().settings.get(_policySettingsKey);
    if (cached is Map) {
      return RemoteVersionPolicy.fromJson(Map<String, dynamic>.from(cached));
    }
    return RemoteVersionPolicy.defaults();
  }

  Future<void> updateVersionPolicy({
    required bool isAdmin,
    required RemoteVersionPolicy policy,
  }) async {
    if (!isAdmin) {
      throw StateError(
        'Only verified administrators can update remote version policy.',
      );
    }
    final stamped = policy.copyWith(updatedAt: DateTime.now());
    await LocalStore().settings.put(_policySettingsKey, stamped.toJson());
    try {
      final client = SupabaseService.instance.client;
      if (SupabaseService.instance.configured &&
          client != null &&
          SupabaseService.instance.userId != null) {
        await client.from('remote_version_policy').upsert(stamped.toJson());
      }
    } catch (_) {}
  }

  /// Pure deterministic evaluation of installed version vs remote policy.
  VersionCheckResult evaluateVersion({
    required int installedVersionCode,
    required String installedVersionName,
    required RemoteVersionPolicy policy,
  }) {
    if (policy.mandatoryUpdate &&
        installedVersionCode < policy.minSupportedVersionCode) {
      return VersionCheckResult(
        outcome: VersionCheckOutcome.mandatoryUpdate,
        installedVersionName: installedVersionName,
        installedVersionCode: installedVersionCode,
        policy: policy,
      );
    }
    if (installedVersionCode < policy.latestVersionCode) {
      return VersionCheckResult(
        outcome: VersionCheckOutcome.optionalUpdate,
        installedVersionName: installedVersionName,
        installedVersionCode: installedVersionCode,
        policy: policy,
      );
    }
    return VersionCheckResult(
      outcome: VersionCheckOutcome.upToDate,
      installedVersionName: installedVersionName,
      installedVersionCode: installedVersionCode,
      policy: policy,
    );
  }

  Future<VersionCheckResult> checkForUpdates({
    int? installedVersionCodeOverride,
    String? installedVersionNameOverride,
  }) async {
    final code = installedVersionCodeOverride ?? AppVersionConfig.buildNumber;
    final name = installedVersionNameOverride ?? AppVersionConfig.versionName;
    try {
      final policy = await fetchVersionPolicy();
      return evaluateVersion(
        installedVersionCode: code,
        installedVersionName: name,
        policy: policy,
      );
    } catch (_) {
      return VersionCheckResult(
        outcome: VersionCheckOutcome.offlineGrace,
        installedVersionName: name,
        installedVersionCode: code,
        policy: RemoteVersionPolicy.defaults(),
      );
    }
  }

  // --- WhatsApp Beta Sharing ---

  String buildWhatsAppAnnouncement({
    required String versionName,
    required String downloadUrl,
    String? releaseNotes,
  }) {
    final notesLine =
        (releaseNotes != null && releaseNotes.trim().isNotEmpty)
        ? '\nHighlights:\n${releaseNotes.trim()}\n'
        : '';
    return 'Welcome to ChemBuddy Beta Testing!\n\n'
        'A new ChemBuddy beta release is available.\n\n'
        'Version: $versionName\n'
        '$notesLine\n'
        'Download ChemBuddy:\n$downloadUrl\n\n'
        'Please install the application, explore its features, and report any bugs or suggestions using the in-app Feedback section.\n\n'
        'Thank you for helping improve ChemBuddy!';
  }

  Uri buildWhatsAppShareUri(String message) =>
      Uri.parse('https://wa.me/?text=${Uri.encodeComponent(message)}');

  // --- Manual Beta Tester Invitations (Admin-Only, Separate from Installations) ---

  List<BetaTesterInvitation> listInvitations({required bool isAdmin}) {
    if (!isAdmin) return const [];
    final list = LocalStore()
        .all(LocalStore().betaInvitations)
        .map(BetaTesterInvitation.fromJson)
        .toList();
    list.sort((a, b) => b.invitedAt.compareTo(a.invitedAt));
    return list;
  }

  Future<BetaTesterInvitation> addInvitation({
    required bool isAdmin,
    required String name,
    required String contact,
    String invitedVia = 'whatsapp',
    String notes = '',
  }) async {
    if (!isAdmin) {
      throw StateError('Only administrators can manage tester invitations.');
    }
    final item = BetaTesterInvitation(
      id: _uuid.v4(),
      name: name.trim(),
      contact: contact.trim(),
      invitedVia: invitedVia,
      notes: notes.trim(),
      invitedAt: DateTime.now(),
    );
    await LocalStore().put(
      LocalStore().betaInvitations,
      item.id,
      item.toJson(),
    );
    try {
      final client = SupabaseService.instance.client;
      if (SupabaseService.instance.configured &&
          client != null &&
          SupabaseService.instance.userId != null) {
        await client.from('beta_tester_invitations').upsert(item.toJson());
      }
    } catch (_) {}
    return item;
  }

  Future<void> removeInvitation({
    required bool isAdmin,
    required String id,
  }) async {
    if (!isAdmin) {
      throw StateError('Only administrators can remove tester invitations.');
    }
    await LocalStore().delete(LocalStore().betaInvitations, id);
    try {
      final client = SupabaseService.instance.client;
      if (SupabaseService.instance.configured &&
          client != null &&
          SupabaseService.instance.userId != null) {
        await client.from('beta_tester_invitations').delete().eq('id', id);
      }
    } catch (_) {}
  }
}
