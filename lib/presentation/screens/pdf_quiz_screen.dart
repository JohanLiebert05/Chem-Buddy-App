import '../../core/widgets/expressive_motion.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/chemistry_markdown_view.dart';

import '../../core/widgets/glow_card.dart';
import '../../core/widgets/hex_background.dart';
import '../providers/app_providers.dart';
import '../../data/models/library_models.dart';
import '../../data/models/pdf_study_models.dart';
import 'pdf_reader_screen.dart';
import 'smart_flashcards_generate_screen.dart';

class PdfQuizScreen extends ConsumerStatefulWidget {
  const PdfQuizScreen({super.key, required this.quiz, this.docName, this.doc});
  final ChemistryQuiz quiz;
  final String? docName;
  final PdfDoc? doc;

  @override
  ConsumerState<PdfQuizScreen> createState() => _PdfQuizScreenState();
}

class _PdfQuizScreenState extends ConsumerState<PdfQuizScreen> {
  int _currentIndex = 0;
  final Map<int, int> _userAnswers = {};
  bool _submittedCurrent = false;
  bool _finished = false;
  QuizResult? _result;
  bool _generatingWeakQuiz = false;

  Color _getDifficultyColor(QuizDifficulty diff) {
    switch (diff) {
      case QuizDifficulty.easy:
        return AppColors.adaptive(context, AppColors.statusSuccess);
      case QuizDifficulty.medium:
        return AppColors.adaptive(context, AppColors.accentGold);
      case QuizDifficulty.hard:
        return AppColors.adaptive(context, AppColors.statusDanger);
      case QuizDifficulty.mixed:
        return Theme.of(context).colorScheme.primary;
    }
  }

  Future<void> _practiceWeakTopics(QuizResult result) async {
    if (_generatingWeakQuiz) {
      return;
    }
    setState(() => _generatingWeakQuiz = true);
    AppHaptics.confirm();

    try {
      final service = ref.read(pdfAiStudyServiceProvider);
      final store = ref.read(localStoreProvider);

      // Fetch document source text from cache or bundle
      var text = '';
      if (widget.quiz.docId.isNotEmpty) {
        final bundle = store.getDocumentOcrBundle(widget.quiz.docId);
        if (bundle != null) {
          text = bundle.fullText;
        }
      }
      if (text.isEmpty && widget.doc != null) {
        final bundle = store.getDocumentOcrBundle(widget.doc!.id);
        text = bundle?.fullText ?? '';
      }
      if (text.isEmpty) {
        // Fallback: reconstruct context from previous quiz questions & explanations
        text = widget.quiz.questions
            .map(
              (q) =>
                  '${q.question}\n${q.options.join(", ")}\n${q.explanation}\n${q.sourceSnippet ?? ""}',
            )
            .join('\n\n');
      }

      final weakQuiz = await service.generateWeakTopicQuiz(
        previousResult: result,
        sourceText: text,
        documentTitle: widget.docName ?? widget.quiz.sourceFileName,
        docId: widget.quiz.docId,
      );

      await ref.read(appControllerProvider.notifier).saveQuiz(weakQuiz);

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(
            builder: (_) => PdfQuizScreen(
              quiz: weakQuiz,
              docName: widget.docName ?? widget.quiz.sourceFileName,
              doc: widget.doc,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.adaptive(context, AppColors.danger),
            content: Text('Could not generate weak topics quiz: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _generatingWeakQuiz = false);
      }
    }
  }

  void _selectOption(int optionIndex) {
    if (_submittedCurrent) {
      return;
    }
    final isCorrect =
        widget.quiz.questions[_currentIndex].correctIndex == optionIndex;
    if (isCorrect) {
      AppHaptics.confirm();
    } else {
      AppHaptics.warning();
    }
    setState(() {
      _userAnswers[_currentIndex] = optionIndex;
      _submittedCurrent = true;
    });
  }

  void _nextQuestion() {
    if (_currentIndex < widget.quiz.questions.length - 1) {
      setState(() {
        _currentIndex += 1;
        _submittedCurrent = _userAnswers.containsKey(_currentIndex);
      });
    } else {
      _finishQuiz();
    }
  }

  Future<void> _finishQuiz() async {
    var score = 0;
    final weakTopics = <String>{};

    for (var i = 0; i < widget.quiz.questions.length; i++) {
      final q = widget.quiz.questions[i];
      final userAns = _userAnswers[i];
      if (userAns == q.correctIndex) {
        score += 1;
      } else {
        weakTopics.add(q.topic);
      }
    }

    final total = widget.quiz.questions.length;
    final accuracy = total > 0 ? (score / total) * 100 : 0.0;

    final recommended = <String>[];
    if (weakTopics.isNotEmpty) {
      recommended.add('Review weak topics: ${weakTopics.take(3).join(", ")}');
      recommended.add(
        'Generate a targeted 10-card Flashcard deck on these concepts',
      );
    } else {
      recommended.add(
        'Excellent mastery! Move on to the next chapter or try 30 questions',
      );
    }

    final res = QuizResult(
      id: const Uuid().v4(),
      quizId: widget.quiz.id,
      quizTitle: widget.quiz.title,
      score: score,
      totalQuestions: total,
      accuracy: accuracy,
      weakTopics: weakTopics.toList(),
      recommendedRevision: recommended,
      userAnswers: _userAnswers,
      completedAt: DateTime.now(),
    );

    await ref.read(appControllerProvider.notifier).saveQuizResult(res);

    setState(() {
      _result = res;
      _finished = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_finished && _result != null) {
      return _buildResultScreen(_result!);
    }

    if (widget.quiz.questions.isEmpty) {
      return HexBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(
              widget.quiz.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            backgroundColor: Colors.transparent,
            elevation: 0,
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.quiz_outlined,
                    size: 48,
                    color: AppColors.adaptive(context, AppColors.warning),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No Questions Found',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Could not generate quiz questions from this document. Try re-generating or analyzing a different document.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SpringPress(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .primaryContainer,
                        foregroundColor: Theme.of(context)
                            .colorScheme
                            .onPrimaryContainer,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Go Back',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final total = widget.quiz.questions.length;
    final safeIndex = _currentIndex.clamp(0, total - 1);
    final q = widget.quiz.questions[safeIndex];
    final progress = (safeIndex + 1) / total;
    final selectedOption = _userAnswers[safeIndex];

    return HexBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            widget.quiz.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            // Progress Bar
            Row(
              children: [
                Expanded(
                  child: Text(
                    'QUESTION ${_currentIndex + 1} OF $total',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary
                        .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    q.type.name.toUpperCase(),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(
                  Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Question Card
            GlowCard(
              padding: const EdgeInsets.all(16),
              borderColor: Theme.of(context).colorScheme.primary
                  .withValues(alpha: 0.4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (q.topic.isNotEmpty)
                        Expanded(
                          child: Text(
                            q.topic,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _getDifficultyColor(q.difficulty)
                              .withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _getDifficultyColor(q.difficulty)
                                .withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          q.difficulty.label,
                          style: TextStyle(
                            color: AppColors.readableText(
                              context,
                              _getDifficultyColor(q.difficulty),
                            ),
                            fontWeight: FontWeight.w800,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                        child: Text(
                          q.type.label,
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      if (q.pageNumber != null) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary
                                .withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Theme.of(context).colorScheme.primary
                                  .withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.menu_book_rounded,
                                size: 11,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                'Page ${q.pageNumber}',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  ChemistryMarkdownView(
                    text: q.question,
                    textStyle: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      height: 1.35,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  if (widget.doc != null && q.pageNumber != null) ...[
                    const SizedBox(height: 10),
                    SpringPress(
                      child: InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => PdfReaderScreen(
                                doc: widget.doc!,
                                initialPage: q.pageNumber!,
                              ),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHigh
                                .withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Theme.of(context).colorScheme.primary
                                  .withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.find_in_page_outlined,
                                size: 14,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'View on Page ${q.pageNumber} in PDF',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 10,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Options List
            ...List.generate(q.options.length, (optIdx) {
              final optText = q.options[optIdx];
              final isChosen = selectedOption == optIdx;
              final isCorrect = q.correctIndex == optIdx;

              Color borderColor = Theme.of(context).colorScheme.outlineVariant;
              Color textColor = Theme.of(context).colorScheme.onSurface;

              if (_submittedCurrent) {
                if (isCorrect) {
                  borderColor = AppColors.adaptive(
                    context,
                    AppColors.statusSuccess,
                  );
                  textColor = AppColors.adaptive(
                    context,
                    AppColors.statusSuccess,
                  );
                } else if (isChosen && !isCorrect) {
                  borderColor = AppColors.adaptive(
                    context,
                    AppColors.statusDanger,
                  );
                  textColor = AppColors.adaptive(
                    context,
                    AppColors.statusDanger,
                  );
                }
              } else if (isChosen) {
                borderColor = Theme.of(context).colorScheme.primary;
              }

              return AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    if (_submittedCurrent &&
                        (isCorrect || (isChosen && !isCorrect)))
                      BoxShadow(
                        color:
                            (isCorrect
                                    ? AppColors.adaptive(
                                        context,
                                        AppColors.statusSuccess,
                                      )
                                    : AppColors.adaptive(
                                        context,
                                        AppColors.statusDanger,
                                      ))
                                .withValues(alpha: 0.22),
                        blurRadius: 14,
                        offset: const Offset(0, 3),
                      ),
                  ],
                ),
                child: GlowCard(
                  borderColor: borderColor,
                  padding: const EdgeInsets.all(14),
                  onTap: () => _selectOption(optIdx),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _submittedCurrent && isCorrect
                              ? AppColors.adaptive(
                                  context,
                                  AppColors.statusSuccess,
                                )
                              : (_submittedCurrent && isChosen
                                    ? AppColors.adaptive(
                                        context,
                                        AppColors.statusDanger,
                                      )
                                    : (isChosen
                                          ? Theme.of(context)
                                                .colorScheme
                                                .primary
                                          : Theme.of(context)
                                                .colorScheme
                                                .surfaceContainerHigh)),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: borderColor, width: 1),
                        ),
                        child: Text(
                          String.fromCharCode(65 + optIdx), // A, B, C, D
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _submittedCurrent && (isCorrect || isChosen)
                                ? Colors.black
                                : (isChosen
                                      ? Theme.of(context).colorScheme.onPrimary
                                      : Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant),
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ChemistryMarkdownView(
                          text: optText,
                          textStyle: TextStyle(
                            fontSize: 14,
                            fontWeight: isChosen
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: AppColors.readableText(context, textColor),
                            height: 1.35,
                          ),
                        ),
                      ),
                      if (_submittedCurrent && isCorrect)
                        Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.adaptive(
                            context,
                            AppColors.statusSuccess,
                          ),
                          size: 20,
                        )
                      else if (_submittedCurrent && isChosen && !isCorrect)
                        Icon(
                          Icons.cancel_rounded,
                          color: AppColors.adaptive(
                            context,
                            AppColors.statusDanger,
                          ),
                          size: 20,
                        ),
                    ],
                  ),
                ),
              );
            }),

            // Explanation Card (Visible after answering)
            if (_submittedCurrent) ...[
              const SizedBox(height: 10),
              GlowCard(
                borderColor:
                    (selectedOption == q.correctIndex
                            ? AppColors.adaptive(context, AppColors.success)
                            : AppColors.adaptive(context, AppColors.warning))
                        .withValues(alpha: 0.5),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          selectedOption == q.correctIndex
                              ? Icons.check_circle
                              : Icons.info_outline,
                          color: selectedOption == q.correctIndex
                              ? AppColors.adaptive(context, AppColors.success)
                              : AppColors.adaptive(context, AppColors.warning),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          selectedOption == q.correctIndex
                              ? 'Correct Explanation'
                              : 'Academic Explanation',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: selectedOption == q.correctIndex
                                ? AppColors.adaptive(context, AppColors.success)
                                : AppColors.adaptive(
                                    context,
                                    AppColors.warning,
                                  ),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ChemistryMarkdownView(
                      text: q.explanation,
                      textStyle: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                    if (q.sourceSnippet != null &&
                        q.sourceSnippet!.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.primary
                                .withValues(alpha: 0.25),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.format_quote_rounded,
                                  size: 13,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'PDF Source Excerpt (Page ${q.pageNumber ?? 1})',
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 10.5,
                                  ),
                                ),
                                const Spacer(),
                                if (widget.doc != null && q.pageNumber != null)
                                  SpringPress(
                                    child: GestureDetector(
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute<void>(
                                            builder: (_) => PdfReaderScreen(
                                              doc: widget.doc!,
                                              initialPage: q.pageNumber!,
                                            ),
                                          ),
                                        );
                                      },
                                      child: Row(
                                        children: [
                                          Text(
                                            'Jump to Page',
                                            style: TextStyle(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 11,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '"${q.sourceSnippet}"',
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                fontSize: 11,
                                fontStyle: FontStyle.italic,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (q.numerical != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ChemistryMarkdownView(
                              text: '**Formula**: ${q.numerical!.formula}',
                              textStyle: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 11.5,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            ChemistryMarkdownView(
                              text:
                                  '**Calculation**: ${q.numerical!.calculation} = ${q.numerical!.answer} ${q.numerical!.unit}',
                              textStyle: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SpringPress(
                child: ElevatedButton(
                  onPressed: _nextQuestion,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .primaryContainer,
                    foregroundColor: Theme.of(context)
                        .colorScheme
                        .onPrimaryContainer,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    _currentIndex == total - 1
                        ? 'View Quiz Results'
                        : 'Next Question →',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Final Results Screen
  Widget _buildResultScreen(QuizResult result) {
    return HexBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text(
            'Quiz Results',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            // Score Card
            GlowCard(
              padding: const EdgeInsets.all(20),
              borderColor: result.accuracy >= 70
                  ? AppColors.adaptive(context, AppColors.success)
                  : AppColors.adaptive(context, AppColors.warning),
              child: Column(
                children: [
                  Text(
                    result.accuracy >= 70
                        ? 'Great Job!'
                        : 'Study Review Needed',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${result.score}',
                        style: TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.w900,
                          color: result.accuracy >= 70
                              ? AppColors.adaptive(context, AppColors.success)
                              : AppColors.adaptive(context, AppColors.warning),
                        ),
                      ),
                      Text(
                        ' / ${result.totalQuestions}',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color:
                          (result.accuracy >= 70
                                  ? AppColors.adaptive(
                                      context,
                                      AppColors.success,
                                    )
                                  : AppColors.adaptive(
                                      context,
                                      AppColors.warning,
                                    ))
                              .withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${result.accuracy.toStringAsFixed(1)}% Accuracy',
                      style: TextStyle(
                        color: result.accuracy >= 70
                            ? AppColors.adaptive(context, AppColors.success)
                            : AppColors.adaptive(context, AppColors.warning),
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Weak Areas Breakdown
            if (result.weakTopics.isNotEmpty) ...[
              Text(
                'Areas for Improvement',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              GlowCard(
                borderColor: AppColors.adaptive(
                  context,
                  AppColors.warning,
                ).withValues(alpha: 0.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'You encountered difficulty with these topics:',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...result.weakTopics.map(
                      (t) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 16,
                              color: AppColors.adaptive(
                                context,
                                AppColors.warning,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                t,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Comprehensive Question-by-Question Review
            Text(
              'Question Breakdown',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            ...List.generate(widget.quiz.questions.length, (i) {
              final q = widget.quiz.questions[i];
              final userAns = _userAnswers[i];
              final isCorrect = userAns == q.correctIndex;
              final chosenText = (userAns != null && userAns < q.options.length)
                  ? q.options[userAns]
                  : 'Not answered';
              final correctText = q.correctIndex < q.options.length
                  ? q.options[q.correctIndex]
                  : '';

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlowCard(
                  borderColor:
                      (isCorrect
                              ? AppColors.adaptive(context, AppColors.success)
                              : AppColors.adaptive(context, AppColors.danger))
                          .withValues(alpha: 0.4),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            isCorrect ? Icons.check_circle : Icons.cancel,
                            color: isCorrect
                                ? AppColors.adaptive(context, AppColors.success)
                                : AppColors.adaptive(context, AppColors.danger),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ChemistryMarkdownView(
                              text: '**Q${i + 1}.** ${q.question}',
                              textStyle: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: Theme.of(context).colorScheme.onSurface,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (!isCorrect) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Your Choice: ',
                              style: TextStyle(
                                color: AppColors.adaptive(
                                  context,
                                  AppColors.danger,
                                ),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Expanded(
                              child: ChemistryMarkdownView(
                                text: chosenText,
                                textStyle: TextStyle(
                                  color: AppColors.adaptive(
                                    context,
                                    AppColors.danger,
                                  ),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Correct Answer: ',
                              style: TextStyle(
                                color: AppColors.adaptive(
                                  context,
                                  AppColors.success,
                                ),
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                            Expanded(
                              child: ChemistryMarkdownView(
                                text: correctText,
                                textStyle: TextStyle(
                                  color: AppColors.adaptive(
                                    context,
                                    AppColors.success,
                                  ),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Correct: ',
                              style: TextStyle(
                                color: AppColors.adaptive(
                                  context,
                                  AppColors.success,
                                ),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Expanded(
                              child: ChemistryMarkdownView(
                                text: '$chosenText ✓',
                                textStyle: TextStyle(
                                  color: AppColors.adaptive(
                                    context,
                                    AppColors.success,
                                  ),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (q.explanation.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ChemistryMarkdownView(
                                text: q.explanation,
                                textStyle: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  fontSize: 12,
                                  height: 1.3,
                                ),
                              ),
                              if (q.pageNumber != null) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary
                                            .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        '📖 Page ${q.pageNumber}',
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                    if (widget.doc != null) ...[
                                      const Spacer(),
                                      SpringPress(
                                        child: GestureDetector(
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute<void>(
                                                builder: (_) => PdfReaderScreen(
                                                  doc: widget.doc!,
                                                  initialPage: q.pageNumber!,
                                                ),
                                              ),
                                            );
                                          },
                                          child: Text(
                                            'Open Page in PDF →',
                                            style: TextStyle(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),

            // Recommended Next Step
            Text(
              'Recommended Next Step',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            GlowCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...result.recommendedRevision.map(
                    (r) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('👉 ', style: TextStyle(fontSize: 14)),
                          Expanded(
                            child: Text(
                              r,
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                fontSize: 13,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (result.weakTopics.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: SpringPress(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .primaryContainer,
                            foregroundColor: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 3,
                            shadowColor: Theme.of(context).colorScheme.primary
                                .withValues(alpha: 0.4),
                          ),
                          onPressed: _generatingWeakQuiz
                              ? null
                              : () => _practiceWeakTopics(result),
                          icon: _generatingWeakQuiz
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                                )
                              : const Icon(
                                  Icons.fitness_center_rounded,
                                  size: 18,
                                ),
                          label: Text(
                            _generatingWeakQuiz
                                ? 'Generating Targeted Quiz...'
                                : '🎯 Practice Weak Topics',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SpringPress(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: Theme.of(context).colorScheme.primary
                                  .withValues(alpha: 0.5),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => SmartFlashcardsGenerateScreen(
                                  prefilledTopic: result.weakTopics.join(', '),
                                ),
                              ),
                            );
                          },
                          icon: Icon(
                            Icons.style_outlined,
                            color: Theme.of(context).colorScheme.primary,
                            size: 18,
                          ),
                          label: Text(
                            'Create Flashcards on Weak Topics',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: SpringPress(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context)
                            .colorScheme
                            .onSurface,
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          _currentIndex = 0;
                          _userAnswers.clear();
                          _submittedCurrent = false;
                          _finished = false;
                          _result = null;
                        });
                      },
                      child: const Text(
                        'Retake Quiz',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SpringPress(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .primaryContainer,
                        foregroundColor: Theme.of(context)
                            .colorScheme
                            .onPrimaryContainer,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Done',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
