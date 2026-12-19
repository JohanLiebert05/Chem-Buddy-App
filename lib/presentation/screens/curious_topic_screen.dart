import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/chemistry/spectroscopy_structure_svg.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/expressive_motion.dart';
import '../../core/widgets/glow_card.dart';
import '../../data/services/curious_catalog.dart';
import '../../data/services/curious_explanation_service.dart';
import '../../data/services/organic_curriculum.dart';
import '../../data/services/organic_progress_repository.dart';
import '../widgets/curious_motion_playground.dart';
import '../widgets/organic_study_background.dart';
import '../widgets/organic_study_diagram.dart';
import 'study_mode_screen.dart';

class CuriousTopicScreen extends StatefulWidget {
  const CuriousTopicScreen({
    super.key,
    required this.topic,
    required this.repository,
    this.explanations,
    this.exploreOnOpen = false,
  });
  final CuriousTopic topic;
  final OrganicProgressRepository repository;
  final CuriousExplanationService? explanations;
  final bool exploreOnOpen;
  @override
  State<CuriousTopicScreen> createState() => _CuriousTopicScreenState();
}

class _CuriousTopicScreenState extends State<CuriousTopicScreen> {
  late final _service = widget.explanations ?? CuriousExplanationService();
  late CuriousTopic _activeTopic = widget.topic;
  CuriousExplanation? _extra;
  bool _busy = false, _showAnswer = false, _showSchematic = false;
  int _focusedBeat = 0;
  String? _error;
  @override
  void initState() {
    super.initState();
    widget.repository.accountChanges?.addListener(_changed);
    if (widget.exploreOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _expand();
      });
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.repository.accountChanges?.removeListener(_changed);
    super.dispose();
  }

  void _stepTopic(int delta) {
    final idx = curiousTopics.indexWhere((t) => t.id == _activeTopic.id);
    if (idx < 0) return;
    final nextIdx = (idx + delta + curiousTopics.length) % curiousTopics.length;
    AppHaptics.selection();
    setState(() {
      _activeTopic = curiousTopics[nextIdx];
      _extra = null;
      _error = null;
      _showAnswer = false;
      _focusedBeat = 0;
    });
  }

  List<String> _splitBeats(String paragraph) {
    final parts = paragraph
        .split(RegExp(r'(?<=[.!?])\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? [paragraph] : parts;
  }

  Future<void> _expand() async {
    if (_busy || !widget.repository.currentAccount()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _service.expand(_activeTopic);
      if (mounted && widget.repository.currentAccount()) {
        setState(() => _extra = result);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not load a fresh explanation. Check your sign-in, connection or daily AI allowance, then try again. The explanation above is still available.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _section(String title, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: GlowCard(
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          child,
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (!widget.repository.currentAccount()) {
      return const Scaffold(
        body: Center(child: Text('Account changed. Reopen Curious.')),
      );
    }
    final topic = _activeTopic;
    final lesson = organicLessons[topic.level - 1];
    final colors = Theme.of(context).colorScheme;
    final diagramKey = topic.id == 'curious_1' || topic.id == 'curious_32'
        ? 'aromatic_cloud'
        : topic.diagram;
    final beats = _splitBeats(topic.answer);
    final topicIndex = curiousTopics.indexWhere((t) => t.id == topic.id);
    String hex(Color color) =>
        '#${color.toARGB32().toRadixString(16).substring(2)}';
    final drawing = SpectroscopyStructureSvg.depict(
      topic.molecule,
      foreground: hex(colors.onSurface),
      background: hex(colors.surfaceContainerLow),
    );
    return ChemistrySectionBackground(
      theme: ChemistrySectionTheme.curious,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Curious'),
          actions: [
            if (topicIndex >= 0) ...[
              IconButton(
                tooltip: 'Previous question',
                onPressed: () => _stepTopic(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Center(
                child: Text(
                  '${topicIndex + 1}/60',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next question',
                onPressed: () => _stepTopic(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
              const SizedBox(width: 6),
            ],
          ],
        ),
        body: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 240),
          switchInCurve: kExpressiveCurve,
          child: ListView(
            key: ValueKey(topic.id),
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.secondaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      topic.theme,
                      style: TextStyle(
                        color: colors.onSecondaryContainer,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Level ${topic.level} · ${topic.molecule.commonName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                topic.question,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  letterSpacing: -0.5,
                  height: 1.24,
                ),
              ),
              const SizedBox(height: 18),

              // 1. Interactive Motion Lab front and center
              _section(
                'See it in motion',
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CuriousMotionPlayground(diagramKey: diagramKey),
                    if (topic.id == 'curious_1')
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          'The ring lies in a plane. The pi cloud extends above and below it. Lobes and shading describe a model of electron density, not visible surfaces around a real molecule.',
                        ),
                      ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SpringPress(
                        child: TextButton.icon(
                          onPressed: () {
                            AppHaptics.selection();
                            setState(() => _showSchematic = !_showSchematic);
                          },
                          icon: Icon(
                            _showSchematic
                                ? Icons.expand_less_rounded
                                : Icons.schema_outlined,
                            size: 18,
                          ),
                          label: Text(
                            _showSchematic
                                ? 'Hide textbook schematic'
                                : 'Show textbook schematic',
                          ),
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: kExpressiveCurve,
                      child: _showSchematic
                          ? Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: OrganicStudyDiagram(diagram: diagramKey),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),

              // 2. Step-through Interactive Beat Reader (preserves full topic.answer for tests & accessibility)
              _section(
                'Start here',
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      topic.answer,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.52,
                        color: colors.onSurface,
                      ),
                    ),
                    if (beats.length > 1) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainer,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.bolt_rounded,
                                  size: 15,
                                  color: colors.primary,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Key beat ${(_focusedBeat % beats.length) + 1} of ${beats.length}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: colors.primary,
                                  ),
                                ),
                                const Spacer(),
                                SpringPress(
                                  child: TextButton(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () {
                                      AppHaptics.lightTap();
                                      setState(
                                        () => _focusedBeat =
                                            (_focusedBeat + 1) % beats.length,
                                      );
                                    },
                                    child: const Text(
                                      'Next beat →',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: Text(
                                beats[_focusedBeat % beats.length],
                                key: ValueKey(_focusedBeat % beats.length),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  height: 1.4,
                                  color: colors.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            _section(
              'Reference structure',
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${topic.molecule.commonName} · ${topic.molecule.formula}',
                  ),
                  const SizedBox(height: 12),
                  if (drawing.svg != null)
                    Semantics(
                      image: true,
                      label: '${topic.molecule.commonName} molecular structure',
                      child: AspectRatio(
                        aspectRatio: 1.65,
                        child: SvgPicture.string(
                          drawing.svg!,
                          excludeFromSemantics: true,
                        ),
                      ),
                    )
                  else
                    const Text('This structure cannot be drawn reliably.'),
                  const SizedBox(height: 8),
                  const Text(
                    'A structural reference or comparison for this question; the teaching diagram above explains the electron pattern or reaction.',
                  ),
                ],
              ),
            ),
            _section(
              'Connect it',
              Text('${lesson.reasoning}\n\nWorked example\n${lesson.example}'),
            ),
            FilledButton.tonalIcon(
              onPressed: _busy || _extra != null ? null : _expand,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_outlined),
              label: Text(
                _busy
                    ? 'Exploring…'
                    : _extra == null
                    ? 'Explore further · new explanation'
                    : 'Further explanation loaded',
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'Optional online explanation with this structure. Uses your AI allowance. Opening a question or choosing Surprise me uses no AI requests.',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(_error!, style: TextStyle(color: colors.error)),
              ),
            if (_extra case final extra?) ...[
              _section(
                'Explore further',
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'AI-assisted explanation · check important details against your course notes.',
                    ),
                    const SizedBox(height: 12),
                    Text(extra.explanation),
                    const SizedBox(height: 16),
                    for (final (i, step) in extra.steps.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text('${i + 1}. $step'),
                      ),
                    Text('Common mix-up\n${extra.mistake}'),
                  ],
                ),
              ),
              _section(
                'Try explaining it',
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(extra.check),
                    TextButton(
                      onPressed: () =>
                          setState(() => _showAnswer = !_showAnswer),
                      child: Text(
                        _showAnswer ? 'Hide explanation' : 'Reveal explanation',
                      ),
                    ),
                    if (_showAnswer) Text(extra.answer),
                  ],
                ),
              ),
            ],
              OutlinedButton.icon(
                icon: const Icon(Icons.school_outlined),
                label: const Text('Study the related 10-minute lesson'),
                onPressed: () async {
                  await openOrganicLesson(
                    context,
                    widget.repository,
                    widget.repository.load(),
                    lesson,
                    curious: true,
                  );
                  if (mounted) setState(() {});
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
