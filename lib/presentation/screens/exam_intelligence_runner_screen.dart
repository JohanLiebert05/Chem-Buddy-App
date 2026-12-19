import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/glow_card.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../data/models/exam_intelligence_models.dart';
import '../../data/models/smart_flashcard.dart';
import '../../data/services/exam_intelligence_engine.dart';
import '../providers/app_providers.dart';

/// Interactive Timed Examination Runner for any generated Exam Intelligence paper.
class ExamIntelligenceRunnerScreen extends ConsumerStatefulWidget {
  const ExamIntelligenceRunnerScreen({
    super.key,
    required this.project,
    required this.paper,
    required this.onAttemptSaved,
  });

  final ExamIntelligenceProject project;
  final GeneratedExamPaper paper;
  final Future<void> Function(ExamAttemptRecord record) onAttemptSaved;

  @override
  ConsumerState<ExamIntelligenceRunnerScreen> createState() =>
      _ExamIntelligenceRunnerScreenState();
}

class _ExamIntelligenceRunnerScreenState
    extends ConsumerState<ExamIntelligenceRunnerScreen> {
  final Map<String, TextEditingController> _controllers = {};
  final Set<String> _markedForReview = {};
  late final DateTime _startedAt;
  late int _remainingSeconds;
  Timer? _timer;
  bool _paused = false;
  int _activeIndex = 0;
  ExamAttemptRecord? _submittedResult;

  @override
  void initState() {
    super.initState();
    _startedAt = DateTime.now();
    _remainingSeconds = widget.paper.durationMinutes * 60;
    for (final q in widget.paper.questions) {
      _controllers[q.number] = TextEditingController();
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_paused && _submittedResult == null && mounted) {
        if (_remainingSeconds > 0) {
          setState(() => _remainingSeconds--);
        } else {
          _submitExam(autoSubmitted: true);
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _formatClock(int totalSec) {
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    final s = totalSec % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _confirmAndSubmit() async {
    final answeredCount = _controllers.values
        .where((c) => c.text.trim().isNotEmpty)
        .length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Submit Practice Examination?'),
        content: Text(
          'You have answered $answeredCount of ${widget.paper.questions.length} questions (${_markedForReview.length} marked for review).\n\nSubmit now to receive rubric-based estimated scores and suggested answers?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Writing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Submit Exam'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _submitExam();
    }
  }

  Future<void> _submitExam({bool autoSubmitted = false}) async {
    _timer?.cancel();
    final answers = {
      for (final entry in _controllers.entries)
        entry.key: entry.value.text.trim(),
    };
    final elapsed =
        (widget.paper.durationMinutes * 60) - _remainingSeconds;
    final engine = ExamIntelligenceEngine();
    final record = engine.evaluateAttempt(
      project: widget.project,
      paper: widget.paper,
      answers: answers,
      startedAt: _startedAt,
      durationSeconds: elapsed.clamp(1, widget.paper.durationMinutes * 60),
    );
    await widget.onAttemptSaved(record);
    if (!mounted) return;
    setState(() => _submittedResult = record);
    if (autoSubmitted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Time is up — your examination was auto-submitted.'),
        ),
      );
    }
  }

  Future<void> _convertWeakToFlashcards(ExamAttemptRecord record) async {
    final service = ref.read(flashcardServiceProvider);
    final weakQs = widget.paper.questions.where((q) {
      final score = record.questionScores[q.number] ?? 0;
      return score < q.marks * 0.65;
    }).toList();
    if (weakQs.isEmpty) return;

    await service.saveGeneratedSet(
      title: '${widget.paper.subject} — Exam Weak Spots',
      sourceFileName: widget.paper.title,
      topic: widget.paper.subject,
      generated: weakQs
          .map(
            (q) => GeneratedCard(
              question: q.question,
              answer: q.suggestedAnswer,
              topic: q.topic,
              subject: widget.paper.subject,
              explanation: q.markingScheme.join(' · '),
              difficulty: q.marks >= 8
                  ? FlashcardDifficulty.hard
                  : FlashcardDifficulty.medium,
              cardType: FlashcardType.examQuestion,
            ),
          )
          .toList(),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved ${weakQs.length} weak exam question(s) into Smart Flashcards!',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (_submittedResult != null) {
      return _buildResultsView(context, _submittedResult!);
    }

    final q = widget.paper.questions[_activeIndex];
    final isMarked = _markedForReview.contains(q.number);

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        title: Text(
          widget.paper.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _remainingSeconds < 300
                  ? AppColors.adaptive(
                      context,
                      AppColors.danger,
                    ).withValues(alpha: 0.16)
                  : colors.primaryContainer,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.timer_outlined,
                  size: 15,
                  color: _remainingSeconds < 300
                      ? AppColors.adaptive(context, AppColors.danger)
                      : colors.onPrimaryContainer,
                ),
                const SizedBox(width: 5),
                Text(
                  _formatClock(_remainingSeconds),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: _remainingSeconds < 300
                        ? AppColors.adaptive(context, AppColors.danger)
                        : colors.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: _paused ? 'Resume timer' : 'Pause timer',
            onPressed: () => setState(() => _paused = !_paused),
            icon: Icon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              onPressed: _confirmAndSubmit,
              child: const Text('Submit'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Question palette bar
          SizedBox(
            height: 52,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: widget.paper.questions.length,
              itemBuilder: (context, idx) {
                final item = widget.paper.questions[idx];
                final selected = idx == _activeIndex;
                final answered =
                    (_controllers[item.number]?.text.trim().isNotEmpty ?? false);
                final flagged = _markedForReview.contains(item.number);

                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      flagged ? '${item.number} ★' : item.number,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: selected,
                    avatar: answered
                        ? Icon(
                            Icons.check_circle,
                            size: 14,
                            color: AppColors.adaptive(
                              context,
                              AppColors.success,
                            ),
                          )
                        : null,
                    onSelected: (_) => setState(() => _activeIndex = idx),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                LiquidGlassContainer(
                  borderRadius: 20,
                  enableBlur: false,
                  padding: const EdgeInsets.all(18),
                  backgroundColor: colors.surfaceContainerLow,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              q.section,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: colors.primaryContainer,
                            label: Text(
                              '${q.marks} Marks',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                          ),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              q.topic,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${q.number}. ${q.question}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.45,
                          color: colors.onSurface,
                        ),
                      ),
                      if (q.internalChoice != null &&
                          q.internalChoice!.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'OR  ${q.internalChoice}',
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.onSurfaceVariant,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                TextField(
                  controller: _controllers[q.number],
                  maxLines: 9,
                  decoration: InputDecoration(
                    labelText: 'Your Answer (${q.number})',
                    hintText:
                        'Write definitions, balanced chemical equations, mechanisms, or calculations…',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 14),

                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          if (isMarked) {
                            _markedForReview.remove(q.number);
                          } else {
                            _markedForReview.add(q.number);
                          }
                        });
                      },
                      icon: Icon(
                        isMarked
                            ? Icons.flag_rounded
                            : Icons.outlined_flag_rounded,
                        size: 17,
                      ),
                      label: Text(isMarked ? 'Marked' : 'Mark Review'),
                    ),
                    const Spacer(),
                    if (_activeIndex > 0)
                      TextButton(
                        onPressed: () => setState(() => _activeIndex--),
                        child: const Text('Previous'),
                      ),
                    const SizedBox(width: 6),
                    if (_activeIndex < widget.paper.questions.length - 1)
                      FilledButton.tonal(
                        onPressed: () => setState(() => _activeIndex++),
                        child: const Text('Next'),
                      )
                    else
                      FilledButton(
                        onPressed: _confirmAndSubmit,
                        child: const Text('Finish & Evaluate'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsView(BuildContext context, ExamAttemptRecord record) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('Exam Evaluation Summary')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
        children: [
          GlowCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Estimated Practice Score',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${record.totalEstimatedMarks.toStringAsFixed(1)} / ${record.maxMarks} (${record.percentage.toStringAsFixed(1)}%)',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Note: Estimated AI/rubric evaluation for self-practice only — not official university grading.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (record.weakTopics.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Weak Topics to Revise:',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in record.weakTopics)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(t, style: const TextStyle(fontSize: 11.5)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => _convertWeakToFlashcards(record),
                    icon: const Icon(Icons.style_outlined, size: 17),
                    label: const Text('Convert Weak Questions to Flashcards'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Question-Wise Rubric & Suggested Answers',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          for (final q in widget.paper.questions)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlowCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${q.number} · ${q.topic}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                        Text(
                          '${(record.questionScores[q.number] ?? 0).toStringAsFixed(1)} / ${q.marks} M',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: colors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(q.question, style: const TextStyle(fontSize: 13)),
                    const Divider(height: 18),
                    Text(
                      'Suggested Model Answer:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.adaptive(context, AppColors.success),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      q.suggestedAnswer,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
