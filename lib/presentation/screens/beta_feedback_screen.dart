import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/glow_card.dart';
import '../../data/models/beta_analytics_models.dart';
import '../../data/services/beta_analytics_service.dart';
import '../providers/app_providers.dart';

/// Optional Beta Tester Feedback, Privacy Opt-Out & Version Release Notes screen.
class BetaFeedbackScreen extends ConsumerStatefulWidget {
  const BetaFeedbackScreen({super.key});

  @override
  ConsumerState<BetaFeedbackScreen> createState() => _BetaFeedbackScreenState();
}

class _BetaFeedbackScreenState extends ConsumerState<BetaFeedbackScreen> {
  final _titleCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  FeedbackCategory _category = FeedbackCategory.bug;
  bool _submitting = false;
  late bool _analyticsEnabled;

  @override
  void initState() {
    super.initState();
    _analyticsEnabled = BetaAnalyticsService.instance.isAnalyticsEnabled;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_titleCtrl.text.trim().isEmpty || _messageCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter both a short title and details.'),
        ),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final profile = ref.read(appControllerProvider).profile;
      await BetaAnalyticsService.instance.submitFeedback(
        category: _category,
        title: _titleCtrl.text,
        message: _messageCtrl.text,
        displayName: profile.fullName.isNotEmpty
            ? profile.fullName
            : 'Beta Tester',
      );
      _titleCtrl.clear();
      _messageCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Thank you! Your beta feedback has been saved.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('Beta Feedback & Version')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 48),
        children: [
          // Version & Release Notes Card
          GlowCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'BETA · v${AppVersionConfig.versionName} (Build ${AppVersionConfig.buildNumber})',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'What\'s New in This Beta',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                for (final note in AppVersionConfig.releaseNotes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '• $note',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                Text(
                  'Known Beta Limitations',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: AppColors.adaptive(context, AppColors.warning),
                  ),
                ),
                const SizedBox(height: 4),
                for (final issue in AppVersionConfig.knownIssues)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      '• $issue',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Feedback Submission Form
          GlowCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Send Beta Feedback',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Report a bug, suggest a chemistry tool, or share UI feedback directly with Prajwal.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final cat in FeedbackCategory.values)
                      ChoiceChip(
                        label: Text(
                          cat.label,
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _category == cat,
                        onSelected: (_) => setState(() => _category = cat),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Short summary',
                    hintText: 'e.g. PDF zoom lag on large textbook',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _messageCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Details',
                    hintText: 'What happened or what would you like improved?',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 14),
                PrimaryButton(
                  label: 'Submit Feedback',
                  icon: Icons.send_rounded,
                  loading: _submitting,
                  onPressed: _submitting ? null : _submit,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Analytics Privacy Notice & Opt-Out
          GlowCard(
            padding: const EdgeInsets.all(16),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Share Anonymous Beta Usage Analytics',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                'Helps improve ChemBuddy by measuring which features are used and detecting crashes. Never collects PDF contents, personal notes, or passwords.',
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
              ),
              value: _analyticsEnabled,
              onChanged: (v) async {
                await BetaAnalyticsService.instance.setAnalyticsEnabled(v);
                setState(() => _analyticsEnabled = v);
              },
            ),
          ),
        ],
      ),
    );
  }
}
