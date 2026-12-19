import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/glow_card.dart';
import '../../../core/widgets/liquid_glass.dart';
import '../../../data/models/beta_release_models.dart';
import '../../../data/services/beta_analytics_service.dart';
import '../../../data/services/beta_release_service.dart';
import '../../providers/app_providers.dart';
import '../beta_download_screen.dart';

enum _ReleaseAdminTab { releases, versionControl, testers }

/// Private Administrator APK Release Manager, WhatsApp Share Hub,
/// Centralized Remote Version Control & Beta Tester Management.
class AdminReleasesScreen extends ConsumerStatefulWidget {
  const AdminReleasesScreen({super.key});

  @override
  ConsumerState<AdminReleasesScreen> createState() =>
      _AdminReleasesScreenState();
}

class _AdminReleasesScreenState extends ConsumerState<AdminReleasesScreen> {
  _ReleaseAdminTab _tab = _ReleaseAdminTab.releases;
  bool _loading = true;
  bool _uploading = false;
  List<AppReleaseRecord> _releases = const [];
  RemoteVersionPolicy _policy = RemoteVersionPolicy.defaults();
  List<BetaTesterInvitation> _invitations = const [];
  int _uniqueFirstOpens = 0;
  int _registeredUsers = 0;
  int _activeWeekly = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final isAdmin = ref.read(appControllerProvider).profile.role == 'admin';
    if (!isAdmin) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    final svc = BetaReleaseService.instance;
    final policy = await svc.fetchVersionPolicy();
    await svc.fetchLatestPublishedRelease();
    final releases = svc.listReleases(isAdmin: true);
    final invites = svc.listInvitations(isAdmin: true);
    try {
      final snap = await BetaAnalyticsService.instance.loadAdminSnapshot(
        isAdmin: true,
        rangeDays: 30,
      );
      _uniqueFirstOpens = snap.firstAppOpens;
      _registeredUsers = snap.totalRegisteredUsers;
      _activeWeekly = snap.activeWeekly;
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _policy = policy;
      _releases = releases;
      _invitations = invites;
      _loading = false;
    });
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _uploadNewApkDialog() async {
    final vNameCtrl = TextEditingController(text: '3.6.1-beta.1');
    final vCodeCtrl = TextEditingController(
      text: '${_policy.latestVersionCode + 1}',
    );
    final notesCtrl = TextEditingController();
    var channel = AppReleaseChannel.beta;
    Uint8List? pickedBytes;
    String? pickedName;
    ApkValidationResult? validation;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Upload New Beta APK (Draft)'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final res = await FilePicker.platform.pickFiles(
                        type: FileType.custom,
                        allowedExtensions: const ['apk'],
                        withData: true,
                      );
                      final file = res?.files.single;
                      if (file == null) return;
                      var bytes = file.bytes;
                      if (bytes == null && !kIsWeb && file.path != null) {
                        bytes = await File(file.path!).readAsBytes();
                      }
                      if (bytes == null) return;
                      final check = BetaReleaseService.instance.validateApkBytes(
                        bytes,
                        filename: file.name,
                      );
                      setLocal(() {
                        pickedBytes = bytes;
                        pickedName = file.name;
                        validation = check;
                      });
                    },
                    icon: const Icon(Icons.upload_file_rounded, size: 18),
                    label: Text(pickedName ?? 'Select .apk file'),
                  ),
                  if (validation != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      validation!.isValid
                          ? 'Valid APK · ${(validation!.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB · SHA-256: ${validation!.sha256Checksum.substring(0, 12)}…'
                          : 'Invalid APK: ${validation!.errorMessage}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: validation!.isValid
                            ? AppColors.adaptive(ctx, AppColors.success)
                            : AppColors.adaptive(ctx, AppColors.danger),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: vNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Version Name',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: vCodeCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Version Code',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<AppReleaseChannel>(
                    initialValue: channel,
                    decoration: const InputDecoration(labelText: 'Channel'),
                    items: AppReleaseChannel.values
                        .map(
                          (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setLocal(() => channel = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Release Notes',
                      hintText: 'What changed in this beta build?',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: (pickedBytes != null && validation?.isValid == true)
                  ? () => Navigator.pop(ctx, true)
                  : null,
              child: const Text('Upload as Draft'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || pickedBytes == null || pickedName == null) return;
    setState(() => _uploading = true);
    try {
      await BetaReleaseService.instance.uploadDraftRelease(
        isAdmin: true,
        apkBytes: pickedBytes!,
        filename: pickedName!,
        versionName: vNameCtrl.text,
        versionCode: int.tryParse(vCodeCtrl.text.trim()) ?? 42,
        releaseNotes: notesCtrl.text,
        channel: channel,
      );
      _toast('APK uploaded as Draft. Review & tap Publish when ready.');
      await _load();
    } catch (e) {
      _toast('Upload error: $e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _showPolicyEditorDialog() async {
    final latestNameCtrl = TextEditingController(
      text: _policy.latestVersionName,
    );
    final latestCodeCtrl = TextEditingController(
      text: '${_policy.latestVersionCode}',
    );
    final minNameCtrl = TextEditingController(
      text: _policy.minSupportedVersionName,
    );
    final minCodeCtrl = TextEditingController(
      text: '${_policy.minSupportedVersionCode}',
    );
    final urlCtrl = TextEditingController(text: _policy.downloadPageUrl);
    final notesCtrl = TextEditingController(text: _policy.releaseNotes);
    var mandatory = _policy.mandatoryUpdate;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Remote Version Policy'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: latestNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Latest Version',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: latestCodeCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Latest Code',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: minNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Min Supported',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: minCodeCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Min Code',
                          ),
                        ),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Mandatory Update Enabled',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'Blocks builds below Min Supported Code until updated',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    value: mandatory,
                    onChanged: (v) => setLocal(() => mandatory = v),
                  ),
                  TextField(
                    controller: urlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Stable Download Page URL',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Update Banner Release Notes',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save Policy'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      await BetaReleaseService.instance.updateVersionPolicy(
        isAdmin: true,
        policy: _policy.copyWith(
          latestVersionName: latestNameCtrl.text.trim(),
          latestVersionCode:
              int.tryParse(latestCodeCtrl.text.trim()) ??
              _policy.latestVersionCode,
          minSupportedVersionName: minNameCtrl.text.trim(),
          minSupportedVersionCode:
              int.tryParse(minCodeCtrl.text.trim()) ??
              _policy.minSupportedVersionCode,
          mandatoryUpdate: mandatory,
          downloadPageUrl: urlCtrl.text.trim().isEmpty
              ? '/beta/download'
              : urlCtrl.text.trim(),
          releaseNotes: notesCtrl.text.trim(),
        ),
      );
      _toast('Remote version policy updated.');
      await _load();
    }
  }

  Future<void> _addInvitationDialog() async {
    final nameCtrl = TextEditingController();
    final contactCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Invited Beta Tester'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Tester Name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: contactCtrl,
              decoration: const InputDecoration(
                labelText: 'WhatsApp / Email (optional)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      await BetaReleaseService.instance.addInvitation(
        isAdmin: true,
        name: nameCtrl.text,
        contact: contactCtrl.text,
        notes: notesCtrl.text,
      );
      _toast('Added ${nameCtrl.text.trim()} to WhatsApp invitation list.');
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isAdmin = ref.watch(appControllerProvider).profile.role == 'admin';

    if (!isAdmin) {
      return const Center(
        child: Text('Admin privileges are required to manage releases.'),
      );
    }

    final downloadUrl = _policy.downloadPageUrl;
    final whatsAppMsg = BetaReleaseService.instance.buildWhatsAppAnnouncement(
      versionName: _policy.latestVersionName,
      downloadUrl: downloadUrl,
      releaseNotes: _policy.releaseNotes,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'APK Releases & Beta Distribution',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: colors.onSurface,
                      ),
                    ),
                    Text(
                      'Supabase Storage (app-releases) · WhatsApp Beta · Remote Version Control',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Preview /beta/download page',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const BetaDownloadScreen(),
                  ),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 19),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Share Beta Release via WhatsApp Card
          GlowCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Share Beta Release (WhatsApp)',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Current Published: v${_policy.latestVersionName} (Build ${_policy.latestVersionCode}) · Stable Link: $downloadUrl',
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () async {
                        final uri = BetaReleaseService.instance
                            .buildWhatsAppShareUri(whatsAppMsg);
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      },
                      icon: const Icon(Icons.share_rounded, size: 17),
                      label: const Text('Share via WhatsApp'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: whatsAppMsg),
                        );
                        _toast('WhatsApp beta announcement copied!');
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Copy Announcement'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: downloadUrl),
                        );
                        _toast('Stable download link copied!');
                      },
                      icon: const Icon(Icons.link_rounded, size: 16),
                      label: const Text('Copy Link'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          LiquidGlassContainer(
            borderRadius: 16,
            enableBlur: false,
            padding: const EdgeInsets.all(6),
            backgroundColor: colors.surfaceContainerLow,
            child: SegmentedButton<_ReleaseAdminTab>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: _ReleaseAdminTab.releases,
                  label: Text('APK Manager'),
                ),
                ButtonSegment(
                  value: _ReleaseAdminTab.versionControl,
                  label: Text('Remote Version'),
                ),
                ButtonSegment(
                  value: _ReleaseAdminTab.testers,
                  label: Text('Beta Testers'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (v) => setState(() => _tab = v.first),
            ),
          ),
          const SizedBox(height: 14),

          if (_loading || _uploading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_tab == _ReleaseAdminTab.releases)
            _buildReleasesTab(context)
          else if (_tab == _ReleaseAdminTab.versionControl)
            _buildVersionControlTab(context)
          else
            _buildTestersTab(context),
        ],
      ),
    );
  }

  Widget _buildReleasesTab(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: _uploadNewApkDialog,
            icon: const Icon(Icons.cloud_upload_outlined, size: 18),
            label: const Text('Upload New APK'),
          ),
        ),
        const SizedBox(height: 12),
        if (_releases.isEmpty)
          GlowCard(
            child: Text(
              'No APK releases uploaded yet. Upload your signed ChemBuddy-beta.apk as a draft, validate its checksum, and publish.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          )
        else
          for (final r in _releases)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlowCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'v${r.versionName} (Build ${r.versionCode})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor:
                              r.status == AppReleaseStatus.published
                              ? AppColors.adaptive(
                                  context,
                                  AppColors.success,
                                ).withValues(alpha: 0.16)
                              : colors.surfaceContainerHighest,
                          label: Text(
                            '${r.channel.label} · ${r.status.label}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${r.apkFilename} · ${(r.apkSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB · ${r.downloadRequestsCount} download req(s)',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (r.sha256Checksum.isNotEmpty)
                      Text(
                        'SHA-256: ${r.sha256Checksum.substring(0, 20)}…',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (r.status != AppReleaseStatus.published)
                          FilledButton(
                            onPressed: () async {
                              await BetaReleaseService.instance.publishRelease(
                                isAdmin: true,
                                releaseId: r.id,
                              );
                              _toast('Published v${r.versionName}!');
                              await _load();
                            },
                            child: const Text('Publish'),
                          ),
                        if (r.status != AppReleaseStatus.archived)
                          OutlinedButton(
                            onPressed: () async {
                              await BetaReleaseService.instance.archiveRelease(
                                isAdmin: true,
                                releaseId: r.id,
                              );
                              _toast('Archived v${r.versionName}.');
                              await _load();
                            },
                            child: const Text('Archive'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildVersionControlTab(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GlowCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Centralized Remote Version Policy',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15.5,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Latest Version: v${_policy.latestVersionName} (Code ${_policy.latestVersionCode})\n'
            'Minimum Supported: v${_policy.minSupportedVersionName} (Code ${_policy.minSupportedVersionCode})\n'
            'Mandatory Update: ${_policy.mandatoryUpdate ? "ENABLED (blocks older builds)" : "Optional (advisory)"}\n'
            'Download Page: ${_policy.downloadPageUrl}\n'
            'Last Updated: ${DateFormat.yMMMd().add_jm().format(_policy.updatedAt)}',
            style: TextStyle(
              fontSize: 13,
              height: 1.55,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _showPolicyEditorDialog,
            icon: const Icon(Icons.edit_outlined, size: 17),
            label: const Text('Edit Remote Version Policy'),
          ),
        ],
      ),
    );
  }

  Widget _buildTestersTab(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlowCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Beta Cohort Breakdown (Distinct Metrics)',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Invited testers are tracked separately from actual app launches — an invitation is never counted as an install.',
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(label: Text('Invited: ${_invitations.length}')),
                  Chip(label: Text('First Launches: $_uniqueFirstOpens')),
                  Chip(label: Text('Registered: $_registeredUsers')),
                  Chip(label: Text('Active (7d): $_activeWeekly')),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: _addInvitationDialog,
                icon: const Icon(Icons.person_add_outlined, size: 17),
                label: const Text('Add Invited Tester'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final inv in _invitations)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlowCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          inv.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${inv.contact.isEmpty ? "WhatsApp invite" : inv.contact} · Invited ${DateFormat.yMMMd().format(inv.invitedAt)}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove',
                    onPressed: () async {
                      await BetaReleaseService.instance.removeInvitation(
                        isAdmin: true,
                        id: inv.id,
                      );
                      await _load();
                    },
                    icon: const Icon(Icons.delete_outline_rounded, size: 19),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
