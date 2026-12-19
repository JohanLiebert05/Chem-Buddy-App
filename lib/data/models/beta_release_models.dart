import 'beta_analytics_models.dart';

enum AppReleaseChannel {
  beta('Beta'),
  stable('Stable');

  const AppReleaseChannel(this.label);
  final String label;
}

enum AppReleaseStatus {
  draft('Draft'),
  published('Published'),
  archived('Archived');

  const AppReleaseStatus(this.label);
  final String label;
}

class AppReleaseRecord {
  const AppReleaseRecord({
    required this.id,
    required this.versionName,
    required this.versionCode,
    required this.storagePath,
    required this.apkFilename,
    required this.apkSizeBytes,
    required this.sha256Checksum,
    required this.createdAt,
    this.channel = AppReleaseChannel.beta,
    this.status = AppReleaseStatus.draft,
    this.packageName = AppVersionConfig.packageName,
    this.minAndroidSdk = 24,
    this.releaseNotes = '',
    this.downloadRequestsCount = 0,
    this.publishedAt,
  });

  final String id;
  final String versionName;
  final int versionCode;
  final AppReleaseChannel channel;
  final AppReleaseStatus status;
  final String storagePath;
  final String apkFilename;
  final int apkSizeBytes;
  final String sha256Checksum;
  final String packageName;
  final int minAndroidSdk;
  final String releaseNotes;
  final int downloadRequestsCount;
  final DateTime? publishedAt;
  final DateTime createdAt;

  AppReleaseRecord copyWith({
    AppReleaseChannel? channel,
    AppReleaseStatus? status,
    String? releaseNotes,
    int? downloadRequestsCount,
    DateTime? publishedAt,
  }) => AppReleaseRecord(
    id: id,
    versionName: versionName,
    versionCode: versionCode,
    channel: channel ?? this.channel,
    status: status ?? this.status,
    storagePath: storagePath,
    apkFilename: apkFilename,
    apkSizeBytes: apkSizeBytes,
    sha256Checksum: sha256Checksum,
    packageName: packageName,
    minAndroidSdk: minAndroidSdk,
    releaseNotes: releaseNotes ?? this.releaseNotes,
    downloadRequestsCount: downloadRequestsCount ?? this.downloadRequestsCount,
    publishedAt: publishedAt ?? this.publishedAt,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'version_name': versionName,
    'version_code': versionCode,
    'channel': channel.name,
    'status': status.name,
    'storage_path': storagePath,
    'apk_filename': apkFilename,
    'apk_size_bytes': apkSizeBytes,
    'sha256_checksum': sha256Checksum,
    'package_name': packageName,
    'min_android_sdk': minAndroidSdk,
    'release_notes': releaseNotes,
    'download_requests_count': downloadRequestsCount,
    'published_at': publishedAt?.toIso8601String(),
    'created_at': createdAt.toIso8601String(),
  };

  factory AppReleaseRecord.fromJson(Map<String, dynamic> json) =>
      AppReleaseRecord(
        id: '${json['id'] ?? ''}',
        versionName: '${json['version_name'] ?? AppVersionConfig.versionName}',
        versionCode:
            (json['version_code'] as num?)?.toInt() ??
            AppVersionConfig.buildNumber,
        channel: AppReleaseChannel.values.firstWhere(
          (e) => e.name == '${json['channel']}',
          orElse: () => AppReleaseChannel.beta,
        ),
        status: AppReleaseStatus.values.firstWhere(
          (e) => e.name == '${json['status']}',
          orElse: () => AppReleaseStatus.draft,
        ),
        storagePath: '${json['storage_path'] ?? ''}',
        apkFilename: '${json['apk_filename'] ?? 'ChemBuddy-beta.apk'}',
        apkSizeBytes: (json['apk_size_bytes'] as num?)?.toInt() ?? 0,
        sha256Checksum: '${json['sha256_checksum'] ?? ''}',
        packageName: '${json['package_name'] ?? AppVersionConfig.packageName}',
        minAndroidSdk: (json['min_android_sdk'] as num?)?.toInt() ?? 24,
        releaseNotes: '${json['release_notes'] ?? ''}',
        downloadRequestsCount:
            (json['download_requests_count'] as num?)?.toInt() ?? 0,
        publishedAt: DateTime.tryParse('${json['published_at'] ?? ''}'),
        createdAt:
            DateTime.tryParse('${json['created_at'] ?? ''}') ?? DateTime.now(),
      );
}

class RemoteVersionPolicy {
  const RemoteVersionPolicy({
    required this.latestVersionName,
    required this.latestVersionCode,
    required this.minSupportedVersionName,
    required this.minSupportedVersionCode,
    required this.mandatoryUpdate,
    required this.channel,
    required this.downloadPageUrl,
    required this.releaseNotes,
    required this.updatedAt,
  });

  final String latestVersionName;
  final int latestVersionCode;
  final String minSupportedVersionName;
  final int minSupportedVersionCode;
  final bool mandatoryUpdate;
  final AppReleaseChannel channel;
  final String downloadPageUrl;
  final String releaseNotes;
  final DateTime updatedAt;

  factory RemoteVersionPolicy.defaults() => RemoteVersionPolicy(
    latestVersionName: AppVersionConfig.versionName,
    latestVersionCode: AppVersionConfig.buildNumber,
    minSupportedVersionName: AppVersionConfig.versionName,
    minSupportedVersionCode: AppVersionConfig.buildNumber,
    mandatoryUpdate: false,
    channel: AppReleaseChannel.beta,
    downloadPageUrl: '/beta/download',
    releaseNotes: AppVersionConfig.releaseNotes.join('\n'),
    updatedAt: DateTime.now(),
  );

  RemoteVersionPolicy copyWith({
    String? latestVersionName,
    int? latestVersionCode,
    String? minSupportedVersionName,
    int? minSupportedVersionCode,
    bool? mandatoryUpdate,
    AppReleaseChannel? channel,
    String? downloadPageUrl,
    String? releaseNotes,
    DateTime? updatedAt,
  }) => RemoteVersionPolicy(
    latestVersionName: latestVersionName ?? this.latestVersionName,
    latestVersionCode: latestVersionCode ?? this.latestVersionCode,
    minSupportedVersionName:
        minSupportedVersionName ?? this.minSupportedVersionName,
    minSupportedVersionCode:
        minSupportedVersionCode ?? this.minSupportedVersionCode,
    mandatoryUpdate: mandatoryUpdate ?? this.mandatoryUpdate,
    channel: channel ?? this.channel,
    downloadPageUrl: downloadPageUrl ?? this.downloadPageUrl,
    releaseNotes: releaseNotes ?? this.releaseNotes,
    updatedAt: updatedAt ?? DateTime.now(),
  );

  Map<String, dynamic> toJson() => {
    'id': 'android',
    'latest_version_name': latestVersionName,
    'latest_version_code': latestVersionCode,
    'min_supported_version_name': minSupportedVersionName,
    'min_supported_version_code': minSupportedVersionCode,
    'mandatory_update': mandatoryUpdate,
    'channel': channel.name,
    'download_page_url': downloadPageUrl,
    'release_notes': releaseNotes,
    'updated_at': updatedAt.toIso8601String(),
  };

  factory RemoteVersionPolicy.fromJson(Map<String, dynamic> json) =>
      RemoteVersionPolicy(
        latestVersionName:
            '${json['latest_version_name'] ?? AppVersionConfig.versionName}',
        latestVersionCode:
            (json['latest_version_code'] as num?)?.toInt() ??
            AppVersionConfig.buildNumber,
        minSupportedVersionName:
            '${json['min_supported_version_name'] ?? AppVersionConfig.versionName}',
        minSupportedVersionCode:
            (json['min_supported_version_code'] as num?)?.toInt() ??
            AppVersionConfig.buildNumber,
        mandatoryUpdate: json['mandatory_update'] as bool? ?? false,
        channel: AppReleaseChannel.values.firstWhere(
          (e) => e.name == '${json['channel']}',
          orElse: () => AppReleaseChannel.beta,
        ),
        downloadPageUrl: '${json['download_page_url'] ?? '/beta/download'}',
        releaseNotes: '${json['release_notes'] ?? ''}',
        updatedAt:
            DateTime.tryParse('${json['updated_at'] ?? ''}') ?? DateTime.now(),
      );
}

enum VersionCheckOutcome {
  upToDate,
  optionalUpdate,
  mandatoryUpdate,
  offlineGrace,
}

class VersionCheckResult {
  const VersionCheckResult({
    required this.outcome,
    required this.installedVersionName,
    required this.installedVersionCode,
    required this.policy,
  });

  final VersionCheckOutcome outcome;
  final String installedVersionName;
  final int installedVersionCode;
  final RemoteVersionPolicy policy;
}

class ApkValidationResult {
  const ApkValidationResult({
    required this.isValid,
    required this.sha256Checksum,
    required this.sizeBytes,
    this.errorMessage,
  });

  final bool isValid;
  final String sha256Checksum;
  final int sizeBytes;
  final String? errorMessage;
}

class BetaTesterInvitation {
  const BetaTesterInvitation({
    required this.id,
    required this.name,
    required this.contact,
    required this.invitedAt,
    this.invitedVia = 'whatsapp',
    this.notes = '',
  });

  final String id;
  final String name;
  final String contact;
  final String invitedVia;
  final String notes;
  final DateTime invitedAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'contact': contact,
    'invited_via': invitedVia,
    'notes': notes,
    'invited_at': invitedAt.toIso8601String(),
  };

  factory BetaTesterInvitation.fromJson(Map<String, dynamic> json) =>
      BetaTesterInvitation(
        id: '${json['id'] ?? ''}',
        name: '${json['name'] ?? ''}',
        contact: '${json['contact'] ?? ''}',
        invitedVia: '${json['invited_via'] ?? 'whatsapp'}',
        notes: '${json['notes'] ?? ''}',
        invitedAt:
            DateTime.tryParse('${json['invited_at'] ?? ''}') ?? DateTime.now(),
      );
}
