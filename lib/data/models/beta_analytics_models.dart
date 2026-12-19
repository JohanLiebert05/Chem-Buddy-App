/// Current ChemBuddy Beta Release metadata (kept in sync with pubspec.yaml).
class AppVersionConfig {
  const AppVersionConfig._();

  static const String versionName = '3.9.8';
  static const int buildNumber = 42;
  static const bool isBeta = true;
  static const String packageName = 'com.chembuddy.chem_buddy';

  static const List<String> releaseNotes = [
    'Apple-inspired Liquid Glass UI with responsive desktop rail & frosted mobile capsule navigation.',
    'New 3D animated crystal lattice ChemBuddy logo & smooth launch splash animation.',
    'Google Drive / Edge-inspired PDF Viewer with thumbnails, outline, search, zoom, rotation & persistent notes.',
    'Intelligent Smart Flashcards with 8 chemistry formats, 6 study modes, real analytics & Delete Older Flashcards.',
    'ChemBuddy Exam Intelligence: upload past PYQs, analyze trends, predict probable questions & export exam PDFs (2/day beta limit).',
    'Basics of Inorganic Chemistry (60 levels + CFSE/18e-/Wade workbench) & India Regional Newsletter.',
  ];

  static const List<String> knownIssues = [
    'Exam Intelligence paper generation is capped at 2 papers/day during beta testing.',
    'Scanned image-only PDFs without embedded text are flagged for review on web; full OCR runs on Android.',
    'Live RSS chemistry feeds require internet connectivity; CURIOUS deep reads work offline.',
  ];
}

enum FeedbackCategory {
  bug('Bug Report'),
  feature('Feature Request'),
  suggestion('Suggestion'),
  uiUx('UI / UX'),
  general('General');

  const FeedbackCategory(this.label);
  final String label;

  String get dbValue => this == FeedbackCategory.uiUx ? 'ui_ux' : name;

  static FeedbackCategory fromDb(String raw) => switch (raw) {
    'bug' => FeedbackCategory.bug,
    'feature' => FeedbackCategory.feature,
    'suggestion' => FeedbackCategory.suggestion,
    'ui_ux' => FeedbackCategory.uiUx,
    _ => FeedbackCategory.general,
  };
}

enum FeedbackStatus {
  open('Open'),
  inReview('In Review'),
  resolved('Resolved');

  const FeedbackStatus(this.label);
  final String label;

  String get dbValue => this == FeedbackStatus.inReview ? 'in_review' : name;

  static FeedbackStatus fromDb(String raw) => switch (raw) {
    'in_review' => FeedbackStatus.inReview,
    'resolved' => FeedbackStatus.resolved,
    _ => FeedbackStatus.open,
  };
}

class AnalyticsEventRecord {
  const AnalyticsEventRecord({
    required this.id,
    required this.installationId,
    required this.eventName,
    required this.featureName,
    required this.appVersion,
    required this.platform,
    required this.createdAt,
    this.userId,
    this.sessionId,
    this.metadata = const {},
    this.synced = false,
  });

  final String id;
  final String installationId;
  final String? userId;
  final String? sessionId;
  final String eventName;
  final String featureName;
  final String appVersion;
  final String platform;
  final Map<String, dynamic> metadata;
  final DateTime createdAt;
  final bool synced;

  AnalyticsEventRecord copyWith({bool? synced}) => AnalyticsEventRecord(
    id: id,
    installationId: installationId,
    userId: userId,
    sessionId: sessionId,
    eventName: eventName,
    featureName: featureName,
    appVersion: appVersion,
    platform: platform,
    metadata: metadata,
    createdAt: createdAt,
    synced: synced ?? this.synced,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'installation_id': installationId,
    'user_id': userId,
    'session_id': sessionId,
    'event_name': eventName,
    'feature_name': featureName,
    'app_version': appVersion,
    'platform': platform,
    'metadata': metadata,
    'created_at': createdAt.toIso8601String(),
    'synced': synced,
  };

  factory AnalyticsEventRecord.fromJson(Map<String, dynamic> json) =>
      AnalyticsEventRecord(
        id: '${json['id'] ?? ''}',
        installationId: '${json['installation_id'] ?? ''}',
        userId: json['user_id'] as String?,
        sessionId: json['session_id'] as String?,
        eventName: '${json['event_name'] ?? ''}',
        featureName: '${json['feature_name'] ?? 'general'}',
        appVersion: '${json['app_version'] ?? AppVersionConfig.versionName}',
        platform: '${json['platform'] ?? 'android'}',
        metadata: json['metadata'] is Map
            ? Map<String, dynamic>.from(json['metadata'] as Map)
            : const {},
        createdAt:
            DateTime.tryParse('${json['created_at'] ?? ''}') ?? DateTime.now(),
        synced: json['synced'] as bool? ?? false,
      );
}

class BetaFeedbackItem {
  const BetaFeedbackItem({
    required this.id,
    required this.category,
    required this.title,
    required this.message,
    required this.appVersion,
    required this.platform,
    required this.createdAt,
    this.installationId,
    this.userId,
    this.displayName = 'Beta Tester',
    this.status = FeedbackStatus.open,
    this.adminNotes = '',
    this.updatedAt,
  });

  final String id;
  final String? installationId;
  final String? userId;
  final String displayName;
  final FeedbackCategory category;
  final String title;
  final String message;
  final String appVersion;
  final String platform;
  final FeedbackStatus status;
  final String adminNotes;
  final DateTime createdAt;
  final DateTime? updatedAt;

  BetaFeedbackItem copyWith({
    FeedbackStatus? status,
    String? adminNotes,
    DateTime? updatedAt,
  }) => BetaFeedbackItem(
    id: id,
    installationId: installationId,
    userId: userId,
    displayName: displayName,
    category: category,
    title: title,
    message: message,
    appVersion: appVersion,
    platform: platform,
    status: status ?? this.status,
    adminNotes: adminNotes ?? this.adminNotes,
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'installation_id': installationId,
    'user_id': userId,
    'display_name': displayName,
    'category': category.dbValue,
    'title': title,
    'message': message,
    'app_version': appVersion,
    'platform': platform,
    'status': status.dbValue,
    'admin_notes': adminNotes,
    'created_at': createdAt.toIso8601String(),
    'updated_at': (updatedAt ?? createdAt).toIso8601String(),
  };

  factory BetaFeedbackItem.fromJson(Map<String, dynamic> json) =>
      BetaFeedbackItem(
        id: '${json['id'] ?? ''}',
        installationId: json['installation_id'] as String?,
        userId: json['user_id'] as String?,
        displayName: '${json['display_name'] ?? 'Beta Tester'}',
        category: FeedbackCategory.fromDb('${json['category'] ?? 'general'}'),
        title: '${json['title'] ?? ''}',
        message: '${json['message'] ?? ''}',
        appVersion: '${json['app_version'] ?? AppVersionConfig.versionName}',
        platform: '${json['platform'] ?? 'android'}',
        status: FeedbackStatus.fromDb('${json['status'] ?? 'open'}'),
        adminNotes: '${json['admin_notes'] ?? ''}',
        createdAt:
            DateTime.tryParse('${json['created_at'] ?? ''}') ?? DateTime.now(),
        updatedAt: DateTime.tryParse('${json['updated_at'] ?? ''}'),
      );
}

class FeatureUsageRank {
  const FeatureUsageRank({
    required this.featureName,
    required this.activeUsers,
    required this.interactions,
    required this.opens,
    required this.adoptionPercent,
  });

  final String featureName;
  final int activeUsers;
  final int interactions;
  final int opens;
  final double adoptionPercent;
}

class FunnelStep {
  const FunnelStep({
    required this.label,
    required this.users,
    required this.conversionPercent,
  });

  final String label;
  final int users;
  final double conversionPercent;
}

class DailyActivePoint {
  const DailyActivePoint({
    required this.label,
    required this.activeUsers,
    required this.events,
  });

  final String label;
  final int activeUsers;
  final int events;
}

class UserActivityRow {
  const UserActivityRow({
    required this.pseudoId,
    required this.displayName,
    required this.appVersion,
    required this.sessions,
    required this.interactions,
    required this.topFeature,
    required this.lastActiveAt,
    required this.firstSeenAt,
    required this.accountStatus,
  });

  final String pseudoId;
  final String displayName;
  final String appVersion;
  final int sessions;
  final int interactions;
  final String topFeature;
  final DateTime lastActiveAt;
  final DateTime firstSeenAt;
  final String accountStatus;
}

class AdminAnalyticsSnapshot {
  const AdminAnalyticsSnapshot({
    required this.generatedAt,
    required this.rangeDays,
    required this.isCloudConnected,
    required this.totalRegisteredUsers,
    required this.firstAppOpens,
    required this.activeToday,
    required this.activeWeekly,
    required this.activeMonthly,
    required this.totalSessions,
    required this.avgSessionSeconds,
    required this.errorCount,
    required this.day1RetentionPercent,
    required this.day7RetentionPercent,
    required this.day30RetentionPercent,
    required this.featureRankings,
    required this.versionDistribution,
    required this.dailyTrend,
    required this.appFunnel,
    required this.examFunnel,
    required this.userActivity,
    required this.feedbackItems,
  });

  final DateTime generatedAt;
  final int rangeDays;
  final bool isCloudConnected;
  final int totalRegisteredUsers;
  final int firstAppOpens;
  final int activeToday;
  final int activeWeekly;
  final int activeMonthly;
  final int totalSessions;
  final int avgSessionSeconds;
  final int errorCount;
  final double day1RetentionPercent;
  final double day7RetentionPercent;
  final double day30RetentionPercent;
  final List<FeatureUsageRank> featureRankings;
  final Map<String, int> versionDistribution;
  final List<DailyActivePoint> dailyTrend;
  final List<FunnelStep> appFunnel;
  final List<FunnelStep> examFunnel;
  final List<UserActivityRow> userActivity;
  final List<BetaFeedbackItem> feedbackItems;
}
