import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/beta_release_models.dart';
import '../../data/services/beta_release_service.dart';
import '../../presentation/screens/beta_download_screen.dart';
import 'branding/chembuddy_logo.dart';
import 'glow_card.dart';

/// Checks centralized Supabase remote version policy on startup and resume.
///
/// - Enforces mandatory updates cleanly when installed build < minSupportedVersionCode.
/// - Never locks users out during temporary offline/network outages (offline grace).
class RemoteVersionGate extends StatefulWidget {
  const RemoteVersionGate({
    super.key,
    required this.child,
    this.installedVersionCodeOverride,
    this.installedVersionNameOverride,
  });

  final Widget child;
  final int? installedVersionCodeOverride;
  final String? installedVersionNameOverride;

  @override
  State<RemoteVersionGate> createState() => _RemoteVersionGateState();
}

class _RemoteVersionGateState extends State<RemoteVersionGate>
    with WidgetsBindingObserver {
  VersionCheckResult? _result;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkVersion();
  }

  @override
  void didUpdateWidget(covariant RemoteVersionGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.installedVersionCodeOverride !=
            widget.installedVersionCodeOverride ||
        oldWidget.installedVersionNameOverride !=
            widget.installedVersionNameOverride) {
      _checkVersion();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkVersion();
    }
  }

  Future<void> _checkVersion() async {
    if (_checking) return;
    _checking = true;
    try {
      final res = await BetaReleaseService.instance.checkForUpdates(
        installedVersionCodeOverride: widget.installedVersionCodeOverride,
        installedVersionNameOverride: widget.installedVersionNameOverride,
      );
      if (mounted) setState(() => _result = res);
    } finally {
      _checking = false;
    }
  }

  Future<void> _openUpdateDestination(RemoteVersionPolicy policy) async {
    final url = policy.downloadPageUrl.trim();
    if (url.startsWith('http://') || url.startsWith('https://')) {
      final uri = Uri.tryParse(url);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const BetaDownloadScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = _result;
    if (res != null && res.outcome == VersionCheckOutcome.mandatoryUpdate) {
      final colors = Theme.of(context).colorScheme;
      return Scaffold(
        backgroundColor: colors.surface,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: GlowCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const ChemBuddyLogo(
                        size: 76,
                        animated: true,
                        showBadge: true,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Update Required',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Your ChemBuddy application is outdated.\n\nPlease install the latest version (v${res.policy.latestVersionName}) to continue using ChemBuddy.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Installed: v${res.installedVersionName} (Build ${res.installedVersionCode}) · Minimum: v${res.policy.minSupportedVersionName}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 20),
                      PrimaryButton(
                        label: 'Update Now',
                        icon: Icons.system_update_rounded,
                        onPressed: () => _openUpdateDestination(res.policy),
                      ),
                      const SizedBox(height: 10),
                      TextButton.icon(
                        onPressed: _checkVersion,
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: const Text('Check Again'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return widget.child;
  }
}
