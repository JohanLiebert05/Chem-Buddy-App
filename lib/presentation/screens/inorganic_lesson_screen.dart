import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/utils/haptics.dart';
import '../../core/widgets/glow_card.dart';
import '../../data/models/inorganic_study.dart';
import '../../data/services/inorganic_progress_repository.dart';
import '../widgets/inorganic_study_diagram.dart';
import '../widgets/organic_study_background.dart';

Future<void> openInorganicLesson(
  BuildContext context,
  InorganicProgressRepository repo,
  InorganicProgress progress,
  InorganicLesson lesson,
) async {
  final resume = progress.session?.lesson == lesson.number
      ? progress.session!
      : InorganicSession(lesson: lesson.number, minutes: progress.preferredMinutes);
  progress.session = resume;
  await repo.save(progress);
  if (!context.mounted) return;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => InorganicLessonScreen(
        repository: repo,
        progress: progress,
        session: resume,
        lesson: lesson,
      ),
    ),
  );
}

/// Focused offline lesson runner for Basics of Inorganic Chemistry (5–20 min).
class InorganicLessonScreen extends StatefulWidget {
  const InorganicLessonScreen({
    super.key,
    required this.repository,
    required this.progress,
    required this.session,
    required this.lesson,
  });

  final InorganicProgressRepository repository;
  final InorganicProgress progress;
  final InorganicSession session;
  final InorganicLesson lesson;

  @override
  State<InorganicLessonScreen> createState() => _InorganicLessonScreenState();
}

class _InorganicLessonScreenState extends State<InorganicLessonScreen> {
  late final InorganicSession _session = widget.session;
  late final TextEditingController _reflection = TextEditingController(
    text: _session.reflection,
  );
  Timer? _timer;
  int _phase = 0; // 0: Learn, 1: Mastery Check, 2: Completed
  int? _result;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _phase = _session.phase.clamp(0, 1);
    _reflection.addListener(() {
      _session.reflection = _reflection.text;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase == 2) return;
      if (_phase == 0) {
        _session.learnSeconds++;
      } else {
        _session.practiceSeconds++;
      }
      widget.progress.activeSeconds++;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _reflection.dispose();
    if (_phase != 2 && widget.repository.currentAccount()) {
      unawaited(widget.repository.save(widget.progress).catchError((Object _) {}));
    }
    super.dispose();
  }

  Future<void> _submitQuiz() async {
    if (_submitting) return;
    if (_session.answers.length != widget.lesson.questions.length) {
      setState(() => _error = 'Answer all 3 mastery checks to finish this level.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final score = await widget.repository.finish(
        widget.progress,
        _session,
        widget.lesson,
        DateTime.now(),
      );
      if (!mounted) return;
      AppHaptics.selection();
      setState(() {
        _result = score;
        _phase = 2;
        _submitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not save progress: $e';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final l = widget.lesson;

    return ChemistrySectionBackground(
      theme: ChemistrySectionTheme.inorganic,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text('Level ${l.number} of 60'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text('${_session.minutes} min'),
                ),
              ),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
              children: [
                Text(
                  l.chapter.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.0,
                    fontWeight: FontWeight.w800,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l.title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.45,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l.hook,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontStyle: FontStyle.italic,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),

                if (_phase != 2) ...[
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('Learn'), icon: Icon(Icons.menu_book_outlined, size: 17)),
                      ButtonSegment(value: 1, label: Text('Mastery Check (3)'), icon: Icon(Icons.quiz_outlined, size: 17)),
                    ],
                    selected: {_phase},
                    onSelectionChanged: (s) {
                      AppHaptics.selection();
                      setState(() {
                        _phase = s.first;
                        _session.phase = _phase;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                ],

                if (_phase == 0) ...[
                  InorganicStudyDiagram(kind: l.diagram),
                  const SizedBox(height: 14),
                  _LessonCard(
                    title: 'Core Idea',
                    icon: Icons.lightbulb_outline_rounded,
                    accent: colors.primary,
                    body: l.simple,
                  ),
                  _LessonCard(
                    title: 'Chemical Reasoning',
                    icon: Icons.psychology_outlined,
                    accent: colors.secondary,
                    body: l.reasoning,
                  ),
                  _LessonCard(
                    title: 'MSc Depth',
                    icon: Icons.school_outlined,
                    accent: colors.tertiary,
                    body: l.advanced,
                  ),
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'KEY EQUATION / RULE',
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 0.9,
                            fontWeight: FontWeight.w800,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        SelectableText(
                          l.formula,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _LessonCard(
                    title: 'Worked Example',
                    icon: Icons.calculate_outlined,
                    accent: colors.primary,
                    body: l.example,
                  ),
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.tertiaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.warning_amber_rounded, color: colors.tertiary, size: 19),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Exam Tip: ${l.examTip}',
                            style: TextStyle(
                              fontSize: 12.8,
                              height: 1.42,
                              fontWeight: FontWeight.w600,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const ValueKey('inorganic-start-quiz'),
                      onPressed: () => setState(() {
                        _phase = 1;
                        _session.phase = 1;
                      }),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: const Text('Proceed to 3 Mastery Checks'),
                    ),
                  ),
                ] else if (_phase == 1) ...[
                  for (var qi = 0; qi < l.questions.length; qi++) ...[
                    Builder(
                      builder: (_) {
                        final q = l.questions[qi];
                        final picked = _session.answers[qi];
                        final conf = _session.confidence[qi] ?? 2;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: GlowCard(
                            borderRadius: 20,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Question ${qi + 1} of 3',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: colors.primary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  q.prompt,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    height: 1.38,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                for (var oi = 0; oi < q.options.length; oi++)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: () {
                                        AppHaptics.selection();
                                        setState(() => _session.answers[qi] = oi);
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: picked == oi
                                              ? colors.primaryContainer.withValues(alpha: 0.72)
                                              : colors.surfaceContainerLow,
                                          borderRadius: BorderRadius.circular(14),
                                          border: Border.all(
                                            color: picked == oi
                                                ? colors.primary
                                                : colors.outlineVariant.withValues(alpha: 0.45),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              picked == oi
                                                  ? Icons.radio_button_checked_rounded
                                                  : Icons.radio_button_unchecked_rounded,
                                              size: 18,
                                              color: picked == oi ? colors.primary : colors.onSurfaceVariant,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                q.options[oi],
                                                style: TextStyle(
                                                  fontSize: 13.2,
                                                  color: colors.onSurface,
                                                  fontWeight: picked == oi ? FontWeight.w700 : FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      'Confidence:',
                                      style: TextStyle(fontSize: 11.5, color: colors.onSurfaceVariant),
                                    ),
                                    for (final (val, label) in [(0, 'Guessing'), (1, 'Unsure'), (2, 'Solid')])
                                      ChoiceChip(
                                        visualDensity: VisualDensity.compact,
                                        label: Text(label, style: const TextStyle(fontSize: 11)),
                                        selected: conf == val,
                                        onSelected: (_) => setState(() => _session.confidence[qi] = val),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  TextField(
                    controller: _reflection,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Optional study reflection',
                      hintText: 'Note one rule, exception, or trend to remember…',
                      filled: true,
                      fillColor: colors.surfaceContainerLow,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!, style: TextStyle(color: colors.error, fontWeight: FontWeight.w600)),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const ValueKey('inorganic-submit-quiz'),
                      onPressed: _submitting ? null : _submitQuiz,
                      icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
                      label: Text(_submitting ? 'Saving…' : 'Submit & Check Explanations'),
                    ),
                  ),
                ] else ...[
                  GlowCard(
                    borderRadius: 24,
                    backgroundColor: (_result ?? 0) >= 2
                        ? colors.primaryContainer.withValues(alpha: 0.45)
                        : colors.tertiaryContainer.withValues(alpha: 0.45),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (_result ?? 0) >= 2
                              ? 'Level ${l.number} mastered — $_result/3'
                              : 'Scored $_result/3 — review below and retry',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          (_result ?? 0) >= 2
                              ? (l.number < 60
                                  ? 'Level ${l.number + 1} is now unlocked. Any unsure questions were flagged for Weak-Spot Review.'
                                  : 'You completed all 60 levels — MSc Inorganic Master!')
                              : 'Score at least 2/3 to unlock the next level.',
                          style: TextStyle(fontSize: 13.5, color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (var qi = 0; qi < l.questions.length; qi++) ...[
                    Builder(
                      builder: (_) {
                        final q = l.questions[qi];
                        final ok = _session.answers[qi] == q.answer;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: GlowCard(
                            borderRadius: 18,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      ok ? Icons.check_circle_rounded : Icons.cancel_rounded,
                                      size: 18,
                                      color: ok ? colors.primary : colors.error,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        q.prompt,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Correct: ${q.options[q.answer]}',
                                  style: TextStyle(
                                    fontSize: 12.6,
                                    fontWeight: FontWeight.w700,
                                    color: colors.primary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  q.explanation,
                                  style: TextStyle(fontSize: 12.6, height: 1.4, color: colors.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('Back to Inorganic Roadmap'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({
    required this.title,
    required this.icon,
    required this.accent,
    required this.body,
  });

  final String title;
  final IconData icon;
  final Color accent;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlowCard(
        borderRadius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: accent),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              body,
              style: TextStyle(
                fontSize: 13.8,
                height: 1.52,
                color: colors.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
