import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/branding/chembuddy_logo.dart';
import '../../core/widgets/glow_card.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../data/models/beta_analytics_models.dart';
import '../../data/models/beta_release_models.dart';
import '../../data/services/beta_release_service.dart';

/// Permanent WhatsApp-friendly Beta Download Page (`/beta/download`).
/// Automatically resolves and displays the latest published ChemBuddy APK release.
class BetaDownloadScreen extends StatefulWidget {
  const BetaDownloadScreen({super.key});

  @override
  State<BetaDownloadScreen> createState() => _BetaDownloadScreenState();
}

class _BetaDownloadScreenState extends State<BetaDownloadScreen> {
  bool _loading = true;
  bool _downloading = false;
  AppReleaseRecord? _latest;
  RemoteVersionPolicy? _policy;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait<dynamic>([
      BetaReleaseService.instance.fetchLatestPublishedRelease(),
      BetaReleaseService.instance.fetchVersionPolicy(),
    ]);
    if (!mounted) return;
    setState(() {
      _latest = results[0] as AppReleaseRecord?;
      _policy = results[1] as RemoteVersionPolicy;
      _loading = false;
    });
  }

  Future<void> _handleDownload() async {
    setState(() {
      _downloading = true;
      _statusMessage = null;
    });
    final res = await BetaReleaseService.instance.requestSignedDownloadUrl(
      releaseId: _latest?.id,
    );
    if (!mounted) return;
    setState(() => _downloading = false);

    if (res.signedUrl != null) {
      final uri = Uri.tryParse(res.signedUrl!);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        setState(
          () => _statusMessage =
              'Download started. Open the APK from your Downloads folder to install.',
        );
        return;
      }
    }
    setState(() => _statusMessage = res.error);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final versionName =
        _latest?.versionName ??
        _policy?.latestVersionName ??
        AppVersionConfig.versionName;
    final versionCode =
        _latest?.versionCode ??
        _policy?.latestVersionCode ??
        AppVersionConfig.buildNumber;
    final releaseNotes =
        (_latest?.releaseNotes.isNotEmpty == true
                ? _latest!.releaseNotes
                : _policy?.releaseNotes) ??
            AppVersionConfig.releaseNotes.join('\n• ');
    final sizeMb = (_latest?.apkSizeBytes ?? 0) > 0
        ? '${(_latest!.apkSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
        : 'Universal Android APK';
    final releaseDate = DateFormat.yMMMd().format(
      _latest?.publishedAt ?? _policy?.updatedAt ?? DateTime.now(),
    );

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        backgroundColor: colors.surface,
        title: const Text('ChemBuddy Beta Download'),
        actions: [
          IconButton(
            tooltip: 'Refresh latest release',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
                  children: [
                    LiquidGlassContainer(
                      borderRadius: 26,
                      enableBlur: false,
                      backgroundColor: colors.surfaceContainerLow,
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const ChemBuddyLogo(
                            size: 88,
                            animated: true,
                            showBadge: true,
                          ),
                          const SizedBox(height: 14),
                          const ChemBuddyWordmark(fontSize: 28),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Latest Beta · v$versionName (Build $versionCode)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              _InfoPill(Icons.android_rounded, 'Android 7.0+'),
                              _InfoPill(Icons.sd_storage_outlined, sizeMb),
                              _InfoPill(Icons.calendar_today_outlined, releaseDate),
                            ],
                          ),
                          const SizedBox(height: 20),
                          PrimaryButton(
                            label: 'Download ChemBuddy APK',
                            icon: Icons.download_rounded,
                            loading: _downloading,
                            onPressed: _downloading ? null : _handleDownload,
                          ),
                          if (_statusMessage != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              _statusMessage!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                          if (_latest != null &&
                              _latest!.sha256Checksum.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              'SHA-256: ${_latest!.sha256Checksum.substring(0, 16)}…',
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    GlowCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Release Notes',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: colors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            releaseNotes,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    GlowCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'How to Install on Android',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: colors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '1. Tap "Download ChemBuddy APK" above.\n'
                            '2. Open the downloaded .apk file from your browser or Files app.\n'
                            '3. If Android asks, enable "Allow from this source" (Install unknown apps).\n'
                            '4. Tap Install, then open ChemBuddy and sign in or try Guest Mode.\n'
                            '5. Share bugs or ideas anytime under Profile → Beta Feedback.',
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.5,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Beta Disclaimer: This is an early beta build distributed directly by Prajwal A Kambar for testing. Updating with future ChemBuddy beta APKs preserves your saved study data.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.adaptive(
                                context,
                                AppColors.warning,
                              ),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: colors.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
