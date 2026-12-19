import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/expressive_motion.dart';
import '../../core/widgets/glow_card.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../data/models/library_models.dart';
import '../../data/remote/notification_service.dart';
import '../providers/app_providers.dart';

/// Redesigned Liquid Glass Notification Studio with witty chemistry study banter
/// and 1st / 3rd semester manual subject-selection nudges.
class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  int _banterSeed = DateTime.now().second;

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appControllerProvider);
    final prefs = appState.notificationPrefs;
    final colors = Theme.of(context).colorScheme;
    final sem = appState.profile.semester;
    final needsManualSubjects =
        (sem == 1 || sem == 3) && appState.subjects.isEmpty;
    final previewQuip = needsManualSubjects
        ? NotificationService.buildMissingSubjectsBanter(
            sem,
            variant: _banterSeed,
          )
        : NotificationService.pickStudyBanter(_banterSeed);

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        backgroundColor: colors.surface,
        title: const Text('Notification Studio'),
        actions: [
          IconButton(
            tooltip: 'Android notification settings',
            onPressed: openAppSettings,
            icon: const Icon(Icons.tune_rounded, size: 20),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 44),
        children: [
          // 1. Master Liquid Glass Header
          LiquidGlassContainer(
            borderRadius: 22,
            enableBlur: false,
            backgroundColor: colors.surfaceContainerLow,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: prefs.enabled
                        ? colors.primaryContainer
                        : colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    prefs.enabled
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_off_outlined,
                    color: prefs.enabled
                        ? colors.onPrimaryContainer
                        : colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        prefs.enabled
                            ? 'Smart Nudges Active'
                            : 'Notifications Paused',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                          color: colors.onSurface,
                        ),
                      ),
                      Text(
                        'Witty chemistry banter, 1-tap attendance & study recall.',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: prefs.enabled,
                  onChanged: (v) {
                    AppHaptics.selection();
                    _save(ref, prefs.copyWith(enabled: v));
                  },
                ),
              ],
            ),
          ),

          // 2. Sem 1 / Sem 3 Missing Subjects Banter Banner
          if (needsManualSubjects) ...[
            const SizedBox(height: 12),
            GlowCard(
              borderColor: AppColors.adaptive(
                context,
                AppColors.warning,
              ).withValues(alpha: 0.55),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.science_outlined,
                        color: AppColors.adaptive(context, AppColors.warning),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          NotificationService.buildMissingSubjectsBanter(
                            sem,
                          ).title,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    NotificationService.buildMissingSubjectsBanter(sem).body,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      ref.read(shellTabProvider.notifier).state = 1;
                    },
                    icon: const Icon(Icons.playlist_add_rounded, size: 17),
                    label: Text('Choose Sem $sem Subjects Manually'),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          // 3. Live Witty Study Banter Preview Card
          GlowCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'LIVE BANTER PREVIEW',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: colors.primary,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Shuffle banter',
                      onPressed: () {
                        AppHaptics.selection();
                        setState(() => _banterSeed++);
                      },
                      icon: const Icon(Icons.shuffle_rounded, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainer,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        previewQuip.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        previewQuip.body,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 4. Classes & Attendance Section
          const SectionTitle('Classes & Attendance'),
          GlowCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Class reminders',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Witty chemistry nudges before lectures & labs',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: prefs.classReminders,
                  onChanged: prefs.enabled
                      ? (v) => _save(ref, prefs.copyWith(classReminders: v))
                      : null,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    '1-tap attendance prompt',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Mark Present or Absent directly from the notification',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: prefs.attendancePromptAtClassStart,
                  onChanged: prefs.enabled
                      ? (v) => _save(
                          ref,
                          prefs.copyWith(attendancePromptAtClassStart: v),
                        )
                      : null,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Morning timetable briefing (8:30 AM)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Daily classes overview with attendance status',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: prefs.dailyTimetable,
                  onChanged: prefs.enabled
                      ? (v) => _save(ref, prefs.copyWith(dailyTimetable: v))
                      : null,
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // 5. Study Banter, Exams & Psychology Facts
          const SectionTitle('Study Banter & Deadlines'),
          GlowCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Witty study & flashcard banter (7:30 PM)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Cheeky chemistry nudges + due active-recall decks',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: prefs.studyReminders,
                  onChanged: prefs.enabled
                      ? (v) => _save(ref, prefs.copyWith(studyReminders: v))
                      : null,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Exam & assignment alerts',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  value: prefs.examReminders && prefs.assignmentReminders,
                  onChanged: prefs.enabled
                      ? (v) => _save(
                          ref,
                          prefs.copyWith(
                            examReminders: v,
                            assignmentReminders: v,
                          ),
                        )
                      : null,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Daily psychology fact (8:00 PM)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'One sharp insight on memory, focus & behavior',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: prefs.dailyPsychologyFact,
                  onChanged: prefs.enabled
                      ? (v) =>
                            _save(ref, prefs.copyWith(dailyPsychologyFact: v))
                      : null,
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // 6. Default Reminder Lead Time
          GlowCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Class reminder lead time',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final m in [5, 10, 15, 30, 60])
                      SpringPress(
                        child: ChoiceChip(
                          label: Text(m == 60 ? '1 hour' : '$m min'),
                          selected: prefs.defaultMinutesBefore == m,
                          onSelected: (_) => _save(
                            ref,
                            prefs.copyWith(defaultMinutesBefore: m),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 7. Quick Test Deck
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () async {
                  await NotificationService.instance
                      .sendTestStudyBanterNotification(
                        semester: sem,
                        missingSubjects: needsManualSubjects,
                      );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Witty study banter notification sent!'),
                    ),
                  );
                },
                icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                label: const Text('Send Study Banter'),
              ),
              FilledButton.tonalIcon(
                onPressed: () async {
                  final repo = ref.read(chemRepositoryProvider);
                  final firstSub = repo.subjects().firstOrNull;
                  await NotificationService.instance.sendTestNotification(
                    stats: repo.overallStats(),
                    testSubjectId: firstSub?.id,
                    testSubjectName: firstSub?.name,
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Attendance test notification sent!'),
                    ),
                  );
                },
                icon: const Icon(Icons.notifications_active_outlined, size: 17),
                label: const Text('Test Attendance'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await NotificationService.instance
                      .sendTestPsychologyFactNotification();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Psychology fact notification sent!'),
                    ),
                  );
                },
                icon: const Icon(Icons.psychology_outlined, size: 17),
                label: const Text('Test Psych Fact'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _save(WidgetRef ref, NotificationPrefs next) async {
    await ref.read(appControllerProvider.notifier).saveNotificationPrefs(next);
  }
}
