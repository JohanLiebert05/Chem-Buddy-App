import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/utils/haptics.dart';
import '../../core/widgets/expressive_motion.dart';
import '../../core/widgets/glow_card.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../data/services/intuition_lab_catalog.dart';
import '../widgets/organic_study_background.dart';

/// "What Happens Next?" — Motion-driven chemistry intuition lab.
///
/// Companion feature to Curious: students pick a micro-experiment, commit to a
/// prediction before seeing the outcome, and watch a smooth molecular/bench
/// simulation scrub cleanly from setup (t = 0) to reaction outcome (t = 1).
class IntuitionLabScreen extends StatefulWidget {
  const IntuitionLabScreen({super.key, this.initialExperimentId});

  final String? initialExperimentId;

  @override
  State<IntuitionLabScreen> createState() => _IntuitionLabScreenState();
}

class _IntuitionLabScreenState extends State<IntuitionLabScreen>
    with SingleTickerProviderStateMixin {
  String _selectedCategory = 'All';
  late int _activeIndex;
  final Map<String, int> _chosenAnswers = <String, int>{};
  int _streak = 0;

  late final AnimationController _motionController;
  int _lastScrubTick = -1;

  List<IntuitionExperiment> get _filtered => intuitionExperiments
      .where((e) => _selectedCategory == 'All' || e.category == _selectedCategory)
      .toList();

  @override
  void initState() {
    super.initState();
    _activeIndex = 0;
    if (widget.initialExperimentId != null) {
      final idx = intuitionExperiments.indexWhere(
        (e) => e.id == widget.initialExperimentId,
      );
      if (idx >= 0) _activeIndex = idx;
    }
    _motionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
      value: 0.08,
    );
  }

  @override
  void dispose() {
    _motionController.dispose();
    super.dispose();
  }

  void _selectExperiment(IntuitionExperiment exp) {
    final list = _filtered;
    final idx = list.indexWhere((e) => e.id == exp.id);
    if (idx < 0) return;
    AppHaptics.selection();
    final alreadyAnswered = _chosenAnswers.containsKey(exp.id);
    setState(() {
      _activeIndex = idx;
    });
    _motionController.stop();
    _motionController.value = alreadyAnswered ? 1.0 : 0.08;
  }

  void _commitPrediction(IntuitionExperiment exp, int optionIndex) {
    AppHaptics.selection();
    final firstTime = !_chosenAnswers.containsKey(exp.id);
    final isCorrect = optionIndex == exp.correctIndex;
    setState(() {
      _chosenAnswers[exp.id] = optionIndex;
      if (firstTime) {
        _streak = isCorrect ? _streak + 1 : 0;
      }
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _motionController.value = 1.0;
    } else {
      _motionController.forward(from: 0.06);
    }
  }

  void _replayExperiment() {
    AppHaptics.selection();
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() {
        _motionController.value = _motionController.value > 0.85 ? 0.25 : 1.0;
      });
      return;
    }
    _motionController.forward(from: 0.0);
  }

  void _onScrub(double v) {
    _motionController.stop();
    _motionController.value = v;
    final tick = (v * 5).round();
    if (tick != _lastScrubTick) {
      _lastScrubTick = tick;
      AppHaptics.lightTap();
    }
  }

  void _stepExperiment(int delta) {
    final list = _filtered;
    if (list.isEmpty) return;
    final next = (_activeIndex + delta).clamp(0, list.length - 1);
    if (next == _activeIndex) return;
    _selectExperiment(list[next]);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final categories = [
      'All',
      ...intuitionExperiments.map((e) => e.category).toSet(),
    ];
    final list = _filtered;
    if (_activeIndex >= list.length) {
      _activeIndex = 0;
    }
    final active = list[_activeIndex];
    final chosen = _chosenAnswers[active.id];
    final revealed = chosen != null;
    final solvedCount = _chosenAnswers.entries
        .where(
          (entry) =>
              intuitionExperiments
                  .firstWhere((e) => e.id == entry.key)
                  .correctIndex ==
              entry.value,
        )
        .length;

    return OrganicStudyBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Intuition Lab'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bolt_rounded,
                        size: 15,
                        color: colors.onSecondaryContainer,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$solvedCount/${intuitionExperiments.length} · $_streak streak',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: colors.onSecondaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
          children: [
            Text(
              'What happens next?',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Predict the chemical outcome first, then run the interactive micro-simulation to test your intuition.',
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),

            // Category filter pills
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final cat in categories)
                  ChoiceChip(
                    label: Text(cat),
                    selected: _selectedCategory == cat,
                    onSelected: (_) {
                      AppHaptics.selection();
                      setState(() {
                        _selectedCategory = cat;
                        _activeIndex = 0;
                      });
                      final first = _filtered.first;
                      _motionController.stop();
                      _motionController.value =
                          _chosenAnswers.containsKey(first.id) ? 1.0 : 0.08;
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // Horizontal experiment selector strip
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final item = list[idx];
                  final isCurrent = idx == _activeIndex;
                  final ans = _chosenAnswers[item.id];
                  final isRight = ans != null && ans == item.correctIndex;
                  return SpringPress(
                    child: Material(
                      color: isCurrent
                          ? colors.primaryContainer
                          : colors.surfaceContainer,
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => _selectExperiment(item),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (ans != null) ...[
                                Icon(
                                  isRight
                                      ? Icons.check_circle_rounded
                                      : Icons.info_outline_rounded,
                                  size: 15,
                                  color: isRight
                                      ? colors.primary
                                      : colors.tertiary,
                                ),
                                const SizedBox(width: 5),
                              ],
                              Text(
                                '${idx + 1}. ${item.title}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: isCurrent
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isCurrent
                                      ? colors.onPrimaryContainer
                                      : colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            // Active Experiment Stage Card
            LiquidGlassContainer(
              borderRadius: 28,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.tertiaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          active.category,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colors.onTertiaryContainer,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          active.reagentBadge,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    active.title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    active.setupSummary,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Interactive Experiment Motion Stage
                  RepaintBoundary(
                    child: Container(
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLowest.withValues(
                          alpha: 0.72,
                        ),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: colors.outlineVariant.withValues(alpha: 0.55),
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                      child: AnimatedBuilder(
                        animation: _motionController,
                        builder: (context, _) {
                          final t = _motionController.value;
                          final stageText = t < 0.34
                              ? active.stageLabels.$1
                              : (t < 0.75
                                    ? active.stageLabels.$2
                                    : active.stageLabels.$3);
                          return Column(
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    revealed
                                        ? Icons.motion_photos_on_rounded
                                        : Icons.lock_clock_outlined,
                                    size: 16,
                                    color: revealed
                                        ? colors.primary
                                        : colors.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      revealed
                                          ? stageText
                                          : '${active.stageLabels.$1} · Make a prediction to run!',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: revealed
                                            ? colors.primary
                                            : colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  if (revealed)
                                    TextButton.icon(
                                      key: const ValueKey(
                                        'intuition-replay-button',
                                      ),
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                      ),
                                      onPressed: _replayExperiment,
                                      icon: const Icon(
                                        Icons.replay_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Replay'),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                height: 178,
                                width: double.infinity,
                                child: CustomPaint(
                                  painter: _IntuitionMotionPainter(
                                    scene: active.motionScene,
                                    progress: revealed ? t : 0.08,
                                    colors: colors,
                                  ),
                                ),
                              ),
                              if (revealed) ...[
                                SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 4,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 7,
                                    ),
                                  ),
                                  child: Slider(
                                    key: const ValueKey(
                                      'intuition-motion-slider',
                                    ),
                                    value: t.clamp(0.0, 1.0),
                                    onChanged: _onScrub,
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),
                  Text(
                    active.question,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // 3 Prediction Options
                  for (var i = 0; i < active.options.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _PredictionOptionTile(
                        key: ValueKey('intuition-option-$i'),
                        index: i,
                        label: active.options[i],
                        isSelected: chosen == i,
                        isCorrect: i == active.correctIndex,
                        isRevealed: revealed,
                        onTap: () => _commitPrediction(active, i),
                      ),
                    ),
                  ],

                  // Instant Mechanistic Insight & Exam Trap
                  if (revealed) ...[
                    const SizedBox(height: 10),
                    GlowCard(
                      borderRadius: 20,
                      backgroundColor: chosen == active.correctIndex
                          ? colors.primaryContainer.withValues(alpha: 0.42)
                          : colors.tertiaryContainer.withValues(alpha: 0.42),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                chosen == active.correctIndex
                                    ? Icons.verified_rounded
                                    : Icons.lightbulb_rounded,
                                size: 19,
                                color: chosen == active.correctIndex
                                    ? colors.primary
                                    : colors.tertiary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  chosen == active.correctIndex
                                      ? 'Spot-on chemical intuition!'
                                      : 'Watch what actually happens in motion',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: colors.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            active.whyItHappens,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: colors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: colors.surfaceContainerHigh.withValues(
                                alpha: 0.7,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  size: 17,
                                  color: colors.error,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Exam Trap: ${active.examTrap}',
                                    style: TextStyle(
                                      fontSize: 12.2,
                                      height: 1.4,
                                      color: colors.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _activeIndex > 0
                            ? () => _stepExperiment(-1)
                            : null,
                        icon: const Icon(Icons.arrow_back_rounded, size: 17),
                        label: const Text('Previous'),
                      ),
                      FilledButton.tonalIcon(
                        key: const ValueKey('intuition-next-button'),
                        onPressed: _activeIndex < list.length - 1
                            ? () => _stepExperiment(1)
                            : null,
                        icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                        label: const Text('Next challenge'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PredictionOptionTile extends StatelessWidget {
  const _PredictionOptionTile({
    super.key,
    required this.index,
    required this.label,
    required this.isSelected,
    required this.isCorrect,
    required this.isRevealed,
    required this.onTap,
  });

  final int index;
  final String label;
  final bool isSelected;
  final bool isCorrect;
  final bool isRevealed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final letter = String.fromCharCode(65 + index);

    Color bg = colors.surfaceContainerLow;
    Color border = colors.outlineVariant;
    IconData? trailingIcon;
    Color? trailingColor;

    if (isRevealed) {
      if (isCorrect) {
        bg = colors.primaryContainer.withValues(alpha: 0.45);
        border = colors.primary;
        trailingIcon = Icons.check_circle_rounded;
        trailingColor = colors.primary;
      } else if (isSelected) {
        bg = colors.errorContainer.withValues(alpha: 0.42);
        border = colors.error;
        trailingIcon = Icons.cancel_rounded;
        trailingColor = colors.error;
      }
    } else if (isSelected) {
      bg = colors.secondaryContainer;
      border = colors.primary;
    }

    return SpringPress(
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border, width: isCorrect && isRevealed ? 1.5 : 1),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isRevealed && isCorrect
                        ? colors.primary
                        : colors.surfaceContainerHighest,
                  ),
                  child: Text(
                    letter,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: isRevealed && isCorrect
                          ? colors.onPrimary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.38,
                      fontWeight: isRevealed && isCorrect
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: 8),
                  Icon(trailingIcon, size: 19, color: trailingColor),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IntuitionMotionPainter extends CustomPainter {
  const _IntuitionMotionPainter({
    required this.scene,
    required this.progress,
    required this.colors,
  });

  final String scene;
  final double progress;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.clamp(0.0, 1.0);
    switch (scene) {
      case 'bromine_test':
        _paintBromineTest(canvas, size, t);
      case 'd2o_shake':
        _paintD2OShake(canvas, size, t);
      case 'chair_e2_lock':
        _paintChairE2Lock(canvas, size, t);
      case 'chemo_ketoester':
        _paintChemoKetoester(canvas, size, t);
      case 'neopentyl_wall':
        _paintNeopentylWall(canvas, size, t);
      case 'electrocyclic_4pi':
        _paintElectrocyclic4Pi(canvas, size, t);
      case 'tollens_mirror':
        _paintTollensMirror(canvas, size, t);
      case 'basicity_duel':
        _paintBasicityDuel(canvas, size, t);
      case 'no2_cooling':
        _paintNo2Cooling(canvas, size, t);
      case 'crown_fluoride':
        _paintCrownFluoride(canvas, size, t);
      case 'kinetic_enolate':
        _paintKineticEnolate(canvas, size, t);
      case 'ir_conjugation':
        _paintIrConjugation(canvas, size, t);
      case 'lucas_test':
        _paintLucasTest(canvas, size, t);
      case 'iodoform_test':
        _paintIodoformTest(canvas, size, t);
      case 'aniline_fc':
        _paintAnilineFc(canvas, size, t);
      case 'alkyne_stereo':
        _paintAlkyneStereo(canvas, size, t);
      case 'pinacol_shift':
        _paintPinacolShift(canvas, size, t);
      case 'trans_effect':
        _paintTransEffect(canvas, size, t);
      case 'cft_shift':
        _paintCftShift(canvas, size, t);
      case 'ms_isotope':
        _paintMsIsotope(canvas, size, t);
      case 'j_coupling':
        _paintJCoupling(canvas, size, t);
      case 'bv_migration':
        _paintBvMigration(canvas, size, t);
      case 'meso_anti':
        _paintMesoAnti(canvas, size, t);
      case 'common_ion':
        _paintCommonIon(canvas, size, t);
      case 'hsab_duel':
        _paintHsabDuel(canvas, size, t);
      case 'jahn_teller':
        _paintJahnTeller(canvas, size, t);
      case 'co_backbond':
        _paintCoBackbond(canvas, size, t);
      case 'spin_crossover':
        _paintSpinCrossover(canvas, size, t);
      case 'kie_deuterium':
        _paintKieDeuterium(canvas, size, t);
      case 'nmr_anisotropy':
        _paintNmrAnisotropy(canvas, size, t);
      default:
        _paintBromineTest(canvas, size, t);
    }
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset center, {
    double fontSize = 11.5,
    Color? color,
    FontWeight weight = FontWeight.w700,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: weight,
          color: color ?? colors.onSurface,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  void _paintBromineTest(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.34;
    final flaskRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, size.height * 0.62),
        width: 84,
        height: 86,
      ),
      const Radius.circular(20),
    );
    // Liquid layer inside test vessel: orange plume enters then fades clear
    final dropPhase = (t / 0.38).clamp(0.0, 1.0);
    final fadePhase = ((t - 0.32) / 0.68).clamp(0.0, 1.0);
    const brOrange = Color(0xFFD95F18);
    final clearTeal = colors.primary.withValues(alpha: 0.16);
    final liquidColor = Color.lerp(
      Color.lerp(clearTeal, brOrange.withValues(alpha: 0.72), dropPhase)!,
      clearTeal,
      fadePhase,
    )!;

    canvas.save();
    canvas.clipRRect(flaskRect);
    canvas.drawRect(
      Rect.fromLTWH(cx - 45, size.height * 0.50, 90, 65),
      Paint()..color = liquidColor,
    );
    canvas.restore();

    canvas.drawRRect(
      flaskRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = colors.onSurfaceVariant,
    );

    // Falling Br2 droplet
    if (t < 0.42) {
      final dropY = size.height * (0.14 + 0.38 * dropPhase);
      canvas.drawCircle(
        Offset(cx, dropY),
        7.5,
        Paint()..color = brOrange,
      );
    }

    // Right side: bromonium -> trans-halohydrin molecular depiction
    final mx = size.width * 0.72;
    final my = size.height * 0.54;
    final c1 = Offset(mx - 26, my + 8);
    final c2 = Offset(mx + 26, my + 8);
    final bondPaint = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = colors.onSurface;
    canvas.drawLine(c1, c2, bondPaint);
    // Double bond fades into cyclic bromonium then anti-addition
    if (t < 0.45) {
      canvas.drawLine(
        c1.translate(0, -6),
        c2.translate(0, -6),
        bondPaint
          ..color = colors.primary.withValues(alpha: 1.0 - t * 2),
      );
    }
    final brPos = Offset.lerp(
      Offset(mx, my - 38),
      Offset(mx - 26, my - 28),
      fadePhase,
    )!;
    canvas.drawLine(c1, brPos, Paint()..strokeWidth = 2.2..color = brOrange);
    if (t > 0.25 && t < 0.72) {
      canvas.drawLine(
        c2,
        brPos,
        Paint()
          ..strokeWidth = 2.0
          ..color = brOrange.withValues(alpha: 1.0 - fadePhase),
      );
    }
    canvas.drawCircle(brPos, 11, Paint()..color = brOrange);
    _drawLabel(canvas, 'Br', brPos, color: Colors.white, fontSize: 10.5);

    if (t > 0.42) {
      final ohAlpha = ((t - 0.42) / 0.58).clamp(0.0, 1.0);
      final ohPos = Offset.lerp(
        Offset(mx + 34, my + 44),
        Offset(mx + 26, my + 34),
        ohAlpha,
      )!;
      canvas.drawLine(
        c2,
        ohPos,
        Paint()
          ..strokeWidth = 2.2
          ..color = colors.primary.withValues(alpha: ohAlpha),
      );
      _drawLabel(
        canvas,
        'OH (anti)',
        ohPos.translate(8, 10),
        color: colors.primary.withValues(alpha: ohAlpha),
        fontSize: 10.5,
      );
    }
    _drawLabel(canvas, 'Cyclohexene + Br₂(aq)', Offset(cx, size.height * 0.91), fontSize: 10.5);
  }

  void _paintD2OShake(Canvas canvas, Size size, double t) {
    final baseY = size.height * 0.78;
    final leftX = 24.0;
    final rightX = size.width - 24.0;
    final axisPaint = Paint()
      ..strokeWidth = 1.6
      ..color = colors.outline;
    canvas.drawLine(Offset(leftX, baseY), Offset(rightX, baseY), axisPaint);

    double xForPpm(double ppm) =>
        leftX + ((6.0 - ppm) / 6.0) * (rightX - leftX);

    // Broad OH peak at 4.6 ppm shrinks to zero as D2O exchanges
    final ohScale = (1.0 - Curves.easeOut.transform(t)).clamp(0.0, 1.0);
    final ohX = xForPpm(4.6);
    if (ohScale > 0.02) {
      final ohPath = Path()..moveTo(ohX - 24, baseY);
      for (var dx = -24.0; dx <= 24.0; dx += 2) {
        final y = baseY - 64 * ohScale * math.exp(-(dx * dx) / 110);
        ohPath.lineTo(ohX + dx, y);
      }
      canvas.drawPath(
        ohPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = colors.tertiary,
      );
    }
    _drawLabel(
      canvas,
      ohScale > 0.25 ? 'OH (δ 4.6)' : 'Exchanged → OD!',
      Offset(ohX, baseY - 76 * math.max(ohScale, 0.28)),
      color: colors.tertiary,
      fontSize: 10.5,
    );

    // CH2 quartet at 3.7 ppm sharpens cleanly
    final ch2X = xForPpm(3.7);
    const qHeights = [0.32, 0.95, 0.95, 0.32];
    for (var i = 0; i < 4; i++) {
      final px = ch2X + (i - 1.5) * 5.5;
      canvas.drawLine(
        Offset(px, baseY),
        Offset(px, baseY - 82 * qHeights[i]),
        Paint()
          ..strokeWidth = 2.2
          ..color = colors.primary,
      );
    }
    _drawLabel(canvas, 'CH₂ (q)', Offset(ch2X, baseY - 94), color: colors.primary, fontSize: 10.5);

    // CH3 triplet at 1.2 ppm stays untouched
    final ch3X = xForPpm(1.2);
    const tHeights = [0.48, 1.0, 0.48];
    for (var i = 0; i < 3; i++) {
      final px = ch3X + (i - 1) * 6.0;
      canvas.drawLine(
        Offset(px, baseY),
        Offset(px, baseY - 92 * tHeights[i]),
        Paint()
          ..strokeWidth = 2.2
          ..color = colors.secondary,
      );
    }
    _drawLabel(canvas, 'CH₃ (t)', Offset(ch3X, baseY - 104), color: colors.secondary, fontSize: 10.5);
    _drawLabel(canvas, 'δ 5.5                4.0                2.5                1.0 ppm', Offset(size.width / 2, baseY + 16), fontSize: 10, color: colors.onSurfaceVariant);
  }

  void _paintChairE2Lock(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.5;
    final cy = size.height * 0.52;
    // Classic chair cyclohexane skeleton
    final p1 = Offset(cx - 64, cy - 12); // C4 (leftmost, holds equatorial t-Bu)
    final p2 = Offset(cx - 22, cy - 30);
    final p3 = Offset(cx + 28, cy - 10);
    final p4 = Offset(cx + 64, cy + 12); // C1 (rightmost, holds equatorial Br)
    final p5 = Offset(cx + 22, cy + 30);
    final p6 = Offset(cx - 28, cy + 10);

    final ringPaint = Paint()
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..color = colors.onSurface;
    final pts = [p1, p2, p3, p4, p5, p6];
    for (var i = 0; i < 6; i++) {
      canvas.drawLine(pts[i], pts[(i + 1) % 6], ringPaint);
    }

    // Bulky equatorial t-Bu anchor on C4
    final tBuPos = p1.translate(-34, 12);
    canvas.drawLine(p1, tBuPos, ringPaint..color = colors.secondary);
    _drawLabel(canvas, 't-Bu (eq lock)', tBuPos.translate(-6, 16), color: colors.secondary, fontSize: 10.5);

    // Equatorial Br on C1 + axial H pointing straight down
    final brPos = p4.translate(34, -10);
    final hAxPos = p3.translate(0, -34);
    canvas.drawLine(p4, brPos, Paint()..strokeWidth = 2.8..color = colors.error);
    _drawLabel(canvas, 'Br (eq)', brPos.translate(10, -10), color: colors.error, fontSize: 11);

    canvas.drawLine(p3, hAxPos, Paint()..strokeWidth = 2.2..color = colors.primary);
    _drawLabel(canvas, 'H (ax, 60° gauche)', hAxPos.translate(0, -10), color: colors.primary, fontSize: 10);

    //Approaching EtO- base bouncing back because no 180° anti-periplanar H exists!
    final bounce = math.sin(t * math.pi);
    final basePos = Offset(
      cx + 14,
      size.height * 0.14 + 18 * bounce,
    );
    _drawLabel(
      canvas,
      t > 0.45 ? 'EtO⁻ blocked: 60° ≠ 180° anti!' : 'EtO⁻ seeks 180° trans-diaxial H',
      basePos,
      color: t > 0.45 ? colors.error : colors.tertiary,
      fontSize: 11,
    );
  }

  void _paintChemoKetoester(Canvas canvas, Size size, double t) {
    final cy = size.height * 0.56;
    final leftX = size.width * 0.25; // Ketone C=O
    final rightX = size.width * 0.73; // Ester C(=O)OEt

    final chainPaint = Paint()
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..color = colors.onSurface;
    canvas.drawLine(Offset(leftX - 28, cy + 14), Offset(leftX, cy), chainPaint);
    canvas.drawLine(Offset(leftX, cy), Offset(size.width * 0.48, cy + 16), chainPaint);
    canvas.drawLine(Offset(size.width * 0.48, cy + 16), Offset(rightX, cy), chainPaint);
    canvas.drawLine(Offset(rightX, cy), Offset(rightX + 30, cy + 14), chainPaint);

    // Ketone carbonyl -> reduces to CH-OH as t -> 1
    final ketO = Offset(leftX, cy - 34);
    canvas.drawLine(Offset(leftX - 3, cy), ketO.translate(-3, 0), Paint()..strokeWidth = 2.6..color = colors.primary);
    if (t < 0.65) {
      canvas.drawLine(
        Offset(leftX + 3, cy),
        ketO.translate(3, 0),
        Paint()
          ..strokeWidth = 2.4
          ..color = colors.primary.withValues(alpha: 1.0 - t * 1.4),
      );
    }
    _drawLabel(
      canvas,
      t > 0.65 ? 'OH (2° alcohol)' : 'Ketone C=O',
      ketO.translate(0, -13),
      color: colors.primary,
      fontSize: 10.8,
    );

    // Ester carbonyl stays untouched with protective resonance halo
    final estO = Offset(rightX, cy - 34);
    canvas.drawLine(Offset(rightX - 3, cy), estO.translate(-3, 0), chainPaint);
    canvas.drawLine(Offset(rightX + 3, cy), estO.translate(3, 0), chainPaint);
    canvas.drawCircle(
      Offset(rightX + 8, cy - 10),
      28,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = colors.tertiary.withValues(alpha: 0.55),
    );
    _drawLabel(canvas, 'Ester C=O (intact)', estO.translate(0, -13), color: colors.tertiary, fontSize: 10.8);
    _drawLabel(canvas, 'OEt', Offset(rightX + 42, cy + 18), fontSize: 10.5);

    // Hydride H- trajectory aiming solely at ketone carbon
    final hPos = Offset.lerp(
      Offset(size.width * 0.48, size.height * 0.16),
      Offset(leftX, cy + 8),
      Curves.easeInOut.transform(t),
    )!;
    if (t < 0.85) {
      canvas.drawCircle(hPos, 9, Paint()..color = colors.secondary);
      _drawLabel(canvas, 'H⁻', hPos, color: colors.onSecondary, fontSize: 10);
    }
  }

  void _paintNeopentylWall(Canvas canvas, Size size, double t) {
    final cy = size.height * 0.54;
    final cAlpha = Offset(size.width * 0.58, cy);
    final brPos = Offset(size.width * 0.80, cy);
    final cBeta = Offset(size.width * 0.40, cy - 4);

    // Huge beta-CMe3 steric shield blocking 180° backside
    canvas.drawCircle(
      cBeta.translate(-10, 0),
      36,
      Paint()..color = colors.error.withValues(alpha: 0.18),
    );
    canvas.drawCircle(
      cBeta.translate(-10, 0),
      36,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = colors.error,
    );
    _drawLabel(canvas, '−C(CH₃)₃\nSteric Wall', cBeta.translate(-10, 0), color: colors.error, fontSize: 10.2);

    final bond = Paint()..strokeWidth = 3..color = colors.onSurface;
    canvas.drawLine(cBeta, cAlpha, bond);
    canvas.drawLine(cAlpha, brPos, bond);
    _drawLabel(canvas, 'CH₂', cAlpha.translate(0, 18), fontSize: 10.5);
    _drawLabel(canvas, 'Br', brPos.translate(12, 0), color: colors.tertiary, fontSize: 12);

    // CN- approaches from left along 180° backside then deflects off CMe3 wall
    final approach = t < 0.55 ? (t / 0.55) : 1.0;
    final deflect = t < 0.55 ? 0.0 : ((t - 0.55) / 0.45);
    final cnPos = Offset(
      size.width * (0.10 + 0.14 * approach - 0.08 * deflect),
      cy + 42 * deflect,
    );
    canvas.drawCircle(cnPos, 12, Paint()..color = colors.primary);
    _drawLabel(canvas, 'CN⁻', cnPos, color: colors.onPrimary, fontSize: 9.5);
  }

  void _paintElectrocyclic4Pi(Canvas canvas, Size size, double t) {
    final cy = size.height * 0.55;
    // Left: Thermal Conrotatory (both lobes rotate clockwise)
    final lx = size.width * 0.27;
    // Right: Photochemical Disrotatory (lobes rotate inward)
    final rx = size.width * 0.73;

    void drawMode(double cx, String title, bool conrotatory, Color accent) {
      final topL = Offset(cx - 26, cy - 22);
      final topR = Offset(cx + 26, cy - 22);
      final botL = Offset(cx - 22, cy + 16);
      final botR = Offset(cx + 22, cy + 16);
      final skel = Paint()
        ..strokeWidth = 2.6
        ..color = colors.onSurface;
      canvas.drawLine(botL, topL, skel);
      canvas.drawLine(topL, topR, skel);
      canvas.drawLine(topR, botR, skel);

      // Rotating p-orbital lobes at botL and botR
      final angleL = (t * math.pi * 0.48);
      final angleR = conrotatory ? (t * math.pi * 0.48) : -(t * math.pi * 0.48);
      for (final (center, ang) in [(botL, angleL), (botR, angleR)]) {
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(ang);
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(0, -13), width: 11, height: 22),
          Paint()..color = accent.withValues(alpha: 0.85),
        );
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(0, 13), width: 11, height: 22),
          Paint()..color = colors.outlineVariant,
        );
        canvas.restore();
      }
      if (t > 0.55) {
        canvas.drawLine(
          botL,
          botR,
          Paint()
            ..strokeWidth = 2.6
            ..color = accent.withValues(alpha: ((t - 0.55) / 0.45).clamp(0, 1)),
        );
      }
      _drawLabel(canvas, title, Offset(cx, size.height * 0.16), color: accent, fontSize: 10.8);
      _drawLabel(
        canvas,
        conrotatory ? 'Conrotatory → trans' : 'Disrotatory → cis',
        Offset(cx, size.height * 0.88),
        color: accent,
        fontSize: 10.2,
      );
    }

    drawMode(lx, 'Heat (Δ · HOMO ψ₂)', true, colors.primary);
    drawMode(rx, 'UV Light (hν · ψ₃)', false, colors.tertiary);
  }

  void _paintTollensMirror(Canvas canvas, Size size, double t) {
    void drawTube(double cx, String label, bool platesSilver) {
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, size.height * 0.52), width: 66, height: 104),
        const Radius.circular(30),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = colors.primary.withValues(alpha: 0.08),
      );
      if (platesSilver && t > 0.15) {
        final silverAlpha = ((t - 0.15) / 0.85).clamp(0.0, 1.0);
        canvas.drawRRect(
          rect.deflate(3),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6 * silverAlpha
            ..color = Color.lerp(
              const Color(0xFF9EA7B2),
              const Color(0xFFE6ECF5),
              0.6,
            )!.withValues(alpha: silverAlpha),
        );
        _drawLabel(
          canvas,
          'Ag⁰ Mirror ✨',
          Offset(cx, size.height * 0.52),
          color: colors.primary,
          fontSize: 10.5,
        );
      } else {
        _drawLabel(
          canvas,
          'Clear Ag⁺',
          Offset(cx, size.height * 0.52),
          color: colors.onSurfaceVariant,
          fontSize: 10.5,
        );
      }
      canvas.drawRRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = colors.onSurfaceVariant,
      );
      _drawLabel(canvas, label, Offset(cx, size.height * 0.90), fontSize: 10.8);
    }

    drawTube(size.width * 0.30, 'Benzaldehyde (PhCHO)', true);
    drawTube(size.width * 0.70, 'Acetophenone (PhCOMe)', false);
  }

  void _paintBasicityDuel(Canvas canvas, Size size, double t) {
    final pyCenter = Offset(size.width * 0.28, size.height * 0.52);
    final prCenter = Offset(size.width * 0.72, size.height * 0.52);

    // Pyridine 6-ring with external orthogonal lone pair
    canvas.drawCircle(
      pyCenter,
      26,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = colors.primary,
    );
    _drawLabel(canvas, '6π intact', pyCenter, color: colors.primary, fontSize: 9.8);
    _drawLabel(canvas, 'Pyridine (sp² LP out)', Offset(pyCenter.dx, size.height * 0.88), fontSize: 10.5);

    // Pyrrole 5-ring with lone pair locked inside 6-pi cloud
    canvas.drawCircle(
      prCenter,
      24,
      Paint()..color = colors.tertiary.withValues(alpha: 0.22),
    );
    canvas.drawCircle(
      prCenter,
      24,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = colors.tertiary,
    );
    _drawLabel(canvas, 'LP in 6π!', prCenter, color: colors.tertiary, fontSize: 9.8);
    _drawLabel(canvas, 'Pyrrole (non-basic)', Offset(prCenter.dx, size.height * 0.88), fontSize: 10.5);

    // H+ moves straight to Pyridine's external lone pair
    final hPos = Offset.lerp(
      Offset(size.width * 0.50, size.height * 0.16),
      pyCenter.translate(32, 0),
      Curves.easeOutCubic.transform(t),
    )!;
    canvas.drawCircle(hPos, 10, Paint()..color = colors.secondary);
    _drawLabel(canvas, 'H⁺', hPos, color: colors.onSecondary, fontSize: 10);
  }

  void _paintNo2Cooling(Canvas canvas, Size size, double t) {
    final bulbCenter = Offset(size.width * 0.5, size.height * 0.48);
    const warmBrown = Color(0xFFB3471B);
    final gasColor = Color.lerp(
      warmBrown.withValues(alpha: 0.72),
      const Color(0xFFE8EEF5).withValues(alpha: 0.22),
      t,
    )!;

    // Ice bath rising around bottom half
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(bulbCenter.dx, size.height * 0.64),
          width: 150,
          height: 58,
        ),
        const Radius.circular(16),
      ),
      Paint()..color = const Color(0xFF6EC6FF).withValues(alpha: 0.18 + 0.25 * t),
    );

    canvas.drawCircle(bulbCenter, 46, Paint()..color = gasColor);
    canvas.drawCircle(
      bulbCenter,
      46,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = colors.onSurfaceVariant,
    );

    // Two NO2 monomers pairing closer into N2O4 dimer
    final sep = 20.0 * (1.0 - 0.68 * t);
    final m1 = bulbCenter.translate(-sep, 0);
    final m2 = bulbCenter.translate(sep, 0);
    if (t > 0.45) {
      canvas.drawLine(
        m1,
        m2,
        Paint()
          ..strokeWidth = 2.6
          ..color = colors.primary,
      );
    }
    canvas.drawCircle(m1, 9, Paint()..color = Color.lerp(warmBrown, colors.primary, t)!);
    canvas.drawCircle(m2, 9, Paint()..color = Color.lerp(warmBrown, colors.primary, t)!);
    _drawLabel(
      canvas,
      t > 0.55 ? 'Diamagnetic N₂O₄ (colourless)' : 'Paramagnetic 2 NO₂• (brown)',
      Offset(bulbCenter.dx, size.height * 0.90),
      fontSize: 10.8,
    );
  }

  void _paintCrownFluoride(Canvas canvas, Size size, double t) {
    final crownCenter = Offset.lerp(
      Offset(size.width * 0.24, size.height * 0.50),
      Offset(size.width * 0.36, size.height * 0.50),
      t,
    )!;
    // 18-Crown-6 oxygen ring
    canvas.drawCircle(
      crownCenter,
      30,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = colors.tertiary,
    );
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      canvas.drawCircle(
        crownCenter + Offset(30 * math.cos(a), 30 * math.sin(a)),
        4.5,
        Paint()..color = colors.error,
      );
    }
    // K+ captured inside crown center
    canvas.drawCircle(crownCenter, 12, Paint()..color = colors.secondary);
    _drawLabel(canvas, 'K⁺', crownCenter, color: colors.onSecondary, fontSize: 10.5);
    _drawLabel(canvas, '18-Crown-6 cage', Offset(crownCenter.dx, size.height * 0.88), fontSize: 10.5);

    // Naked F- shoots right toward R-CH2-Br
    final fPos = Offset.lerp(
      Offset(size.width * 0.44, size.height * 0.50),
      Offset(size.width * 0.76, size.height * 0.50),
      Curves.easeOutBack.transform(t),
    )!;
    canvas.drawCircle(fPos, 13, Paint()..color = colors.primary);
    _drawLabel(canvas, 'F⁻', fPos, color: colors.onPrimary, fontSize: 10.5);
    _drawLabel(
      canvas,
      t > 0.4 ? 'Naked F⁻ unleashed!' : 'Ion-paired KF',
      Offset(size.width * 0.74, size.height * 0.22),
      color: colors.primary,
      fontSize: 11,
    );
  }

  void _paintKineticEnolate(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.52;
    final cy = size.height * 0.56;
    // Cyclohexanone ring with C=O at top, Me at C2 (right), accessible H at C6 (left)
    canvas.drawCircle(
      Offset(cx, cy),
      28,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = colors.onSurface,
    );
    canvas.drawLine(
      Offset(cx, cy - 28),
      Offset(cx, cy - 48),
      Paint()..strokeWidth = 2.8..color = colors.onSurface,
    );
    _drawLabel(canvas, t > 0.5 ? 'O⁻Li⁺' : 'O', Offset(cx, cy - 58), color: colors.primary, fontSize: 11);

    // C2 hindered methyl on right
    canvas.drawLine(Offset(cx + 26, cy - 10), Offset(cx + 52, cy - 20), Paint()..strokeWidth = 2.6..color = colors.error);
    _drawLabel(canvas, 'C2–CH₃ (hindered)', Offset(cx + 76, cy - 32), color: colors.error, fontSize: 10);

    // C6 kinetic site on left forms C=C enolate double bond, then captures Me
    final c6 = Offset(cx - 26, cy - 10);
    if (t > 0.35) {
      canvas.drawLine(
        Offset(cx - 4, cy - 24),
        c6.translate(4, 4),
        Paint()..strokeWidth = 2.6..color = colors.primary,
      );
    }
    final ldaPos = Offset.lerp(
      Offset(size.width * 0.16, size.height * 0.22),
      c6.translate(-22, -10),
      (t * 1.4).clamp(0.0, 1.0),
    )!;
    _drawLabel(
      canvas,
      t > 0.72 ? 'C6–CH₃ (2,6-product!)' : 'Bulky LDA (−78 °C)',
      ldaPos,
      color: colors.primary,
      fontSize: 10.5,
    );
  }

  void _paintIrConjugation(Canvas canvas, Size size, double t) {
    final topY = size.height * 0.22;
    final leftX = 28.0;
    final rightX = size.width - 28.0;
    // IR transmittance baseline at top
    canvas.drawLine(
      Offset(leftX, topY),
      Offset(rightX, topY),
      Paint()..strokeWidth = 1.6..color = colors.outline,
    );

    double xForCm(double cm) =>
        leftX + ((1800 - cm) / 200.0) * (rightX - leftX);

    // Ghost peak at 1715 cm-1 + live peak shifting smoothly from 1715 -> 1680 cm-1
    final ghostX = xForCm(1715);
    final liveCm = 1715 - 35 * Curves.easeInOut.transform(t);
    final liveX = xForCm(liveCm);

    Path bandAt(double centerX, double depth) {
      final path = Path()..moveTo(centerX - 28, topY);
      for (var dx = -28.0; dx <= 28.0; dx += 2) {
        final y = topY + depth * math.exp(-(dx * dx) / 95);
        path.lineTo(centerX + dx, y);
      }
      return path;
    }

    canvas.drawPath(
      bandAt(ghostX, 82),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = colors.outlineVariant,
    );
    canvas.drawPath(
      bandAt(liveX, 94),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..color = colors.primary,
    );

    _drawLabel(
      canvas,
      '1715 cm⁻¹',
      Offset(ghostX - 18, topY + 98),
      color: colors.onSurfaceVariant,
      fontSize: 10.2,
    );
    _drawLabel(
      canvas,
      '${liveCm.round()} cm⁻¹ (conjugated)',
      Offset(liveX + 12, topY + 112),
      color: colors.primary,
      fontSize: 11,
    );
    _drawLabel(
      canvas,
      '1800                       1700                       1600 cm⁻¹',
      Offset(size.width / 2, size.height * 0.92),
      color: colors.onSurfaceVariant,
      fontSize: 10,
    );
  }

  void _paintLucasTest(Canvas canvas, Size size, double t) {
    final labels = [('3°', 0.24, 0.95), ('2°', 0.50, 0.48), ('1°', 0.76, 0.04)];
    for (final (deg, frac, maxCloud) in labels) {
      final cx = size.width * frac;
      final cloud = (t * maxCloud).clamp(0.0, 1.0);
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, size.height * 0.48), width: 48, height: 92),
        const Radius.circular(22),
      );
      canvas.drawRRect(rect, Paint()..color = colors.primary.withValues(alpha: 0.08));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, size.height * 0.58), width: 42, height: 58),
          const Radius.circular(18),
        ),
        Paint()..color = Color.lerp(colors.primary.withValues(alpha: 0.14), const Color(0xFFE2E8F0).withValues(alpha: 0.92), cloud)!,
      );
      canvas.drawRRect(rect, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = colors.onSurfaceVariant);
      _drawLabel(canvas, deg, Offset(cx, size.height * 0.12), fontSize: 11.5);
      _drawLabel(
        canvas,
        cloud > 0.6 ? 'Cloudy now!' : (cloud > 0.2 ? '~5 min' : 'Clear'),
        Offset(cx, size.height * 0.89),
        color: cloud > 0.6 ? colors.primary : colors.onSurfaceVariant,
        fontSize: 10.2,
      );
    }
  }

  void _paintIodoformTest(Canvas canvas, Size size, double t) {
    for (final (cx, title, hits) in [
      (size.width * 0.30, 'Propan-2-one (MeCO)', true),
      (size.width * 0.70, 'Pentan-3-one (EtCO)', false),
    ]) {
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, size.height * 0.50), width: 68, height: 96),
        const Radius.circular(24),
      );
      canvas.drawRRect(rect, Paint()..color = colors.primary.withValues(alpha: 0.07));
      if (hits && t > 0.2) {
        final p = ((t - 0.2) / 0.8).clamp(0.0, 1.0);
        const yCol = Color(0xFFEAB308);
        for (var i = 0; i < 6; i++) {
          final dx = (i - 2.5) * 8.5;
          final dy = size.height * (0.34 + (0.36 + (i % 2) * 0.04) * p);
          canvas.drawCircle(Offset(cx + dx, dy), 5.2, Paint()..color = yCol.withValues(alpha: p));
        }
        _drawLabel(canvas, 'CHI₃(s) ↓', Offset(cx, size.height * 0.50), color: const Color(0xFFCA8A04), fontSize: 10.5);
      } else {
        _drawLabel(canvas, 'No ppt', Offset(cx, size.height * 0.50), color: colors.onSurfaceVariant, fontSize: 10.5);
      }
      canvas.drawRRect(rect, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = colors.onSurfaceVariant);
      _drawLabel(canvas, title, Offset(cx, size.height * 0.89), fontSize: 10.2);
    }
  }

  void _paintAnilineFc(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.50;
    final cy = size.height * 0.58;
    canvas.drawCircle(Offset(cx, cy), 30, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.6..color = colors.onSurface);
    final nPos = Offset(cx, cy - 48);
    canvas.drawLine(Offset(cx, cy - 30), nPos.translate(0, 12), Paint()..strokeWidth = 2.4..color = colors.onSurface);
    _drawLabel(canvas, t > 0.4 ? 'NH₂⁺–AlCl₃⁻' : 'NH₂', nPos, color: t > 0.4 ? colors.error : colors.primary, fontSize: 11);
    final alPos = Offset.lerp(Offset(size.width * 0.18, cy - 48), nPos.translate(-44, 0), (t * 1.4).clamp(0.0, 1.0))!;
    if (t <= 0.4) {
      _drawLabel(canvas, 'AlCl₃', alPos, color: colors.error, fontSize: 11);
    }
    if (t > 0.5) {
      canvas.drawCircle(Offset(cx, cy), 38, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = colors.error.withValues(alpha: ((t - 0.5) * 2).clamp(0.0, 1.0)));
    }
    _drawLabel(
      canvas,
      t > 0.5 ? 'Ring deactivated → FC blocked!' : 'Lewis acid targets –NH₂ lone pair',
      Offset(cx, size.height * 0.90),
      color: t > 0.5 ? colors.error : colors.onSurfaceVariant,
      fontSize: 10.5,
    );
  }

  void _paintAlkyneStereo(Canvas canvas, Size size, double t) {
    final cy = size.height * 0.52;
    void drawSide(double cx, String title, bool isCis, Color col) {
      final c1 = Offset(cx - 20, cy);
      final c2 = Offset(cx + 20, cy);
      final bend = 26 * t;
      final me1 = c1.translate(-22, -bend);
      final me2 = c2.translate(22, isCis ? -bend : bend);
      final p = Paint()..strokeWidth = 2.8..strokeCap = StrokeCap.round..color = col;
      canvas.drawLine(c1, c2, p);
      canvas.drawLine(c1.translate(0, -5), c2.translate(0, -5), p);
      if (t < 0.4) {
        canvas.drawLine(c1.translate(0, 5), c2.translate(0, 5), p..color = col.withValues(alpha: 1 - t * 2.5));
      }
      canvas.drawLine(c1, me1, Paint()..strokeWidth = 2.6..color = colors.onSurface);
      canvas.drawLine(c2, me2, Paint()..strokeWidth = 2.6..color = colors.onSurface);
      _drawLabel(canvas, title, Offset(cx, size.height * 0.16), color: col, fontSize: 10.5);
      _drawLabel(canvas, isCis ? 'cis (Z)' : 'trans (E)', Offset(cx, size.height * 0.88), color: col, fontSize: 10.5);
    }
    drawSide(size.width * 0.27, 'H₂ / Lindlar', true, colors.primary);
    drawSide(size.width * 0.73, 'Na / NH₃(l)', false, colors.tertiary);
  }

  void _paintPinacolShift(Canvas canvas, Size size, double t) {
    final cy = size.height * 0.56;
    final c1 = Offset(size.width * 0.36, cy);
    final c2 = Offset(size.width * 0.64, cy);
    canvas.drawLine(c1, c2, Paint()..strokeWidth = 3..color = colors.onSurface);
    _drawLabel(canvas, t > 0.35 ? 'Ph₂C⁺' : 'Ph₂C–OH₂⁺', c1.translate(0, 22), color: colors.error, fontSize: 10.5);
    _drawLabel(canvas, t > 0.65 ? 'C=O' : 'C(Me)–OH', c2.translate(0, 22), color: colors.primary, fontSize: 10.5);
    final mePos = Offset.lerp(c2.translate(0, -34), c1.translate(-8, -32), ((t - 0.3) / 0.7).clamp(0.0, 1.0))!;
    canvas.drawCircle(mePos, 11, Paint()..color = colors.secondary);
    _drawLabel(canvas, 'Me', mePos, color: colors.onSecondary, fontSize: 9.8);
    _drawLabel(canvas, t > 0.6 ? '1,2-Shift → Ketone!' : 'Stabler cation forms first', Offset(size.width / 2, size.height * 0.89), fontSize: 10.5);
  }

  void _paintTransEffect(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.50;
    final cy = size.height * 0.50;
    final pts = [Offset(cx - 48, cy), Offset(cx + 48, cy), Offset(cx, cy - 44), Offset(cx, cy + 44)];
    final skel = Paint()..strokeWidth = 2.4..color = colors.onSurface;
    for (final p in pts) {
      canvas.drawLine(Offset(cx, cy), p, skel);
    }
    canvas.drawCircle(Offset(cx, cy), 14, Paint()..color = colors.primary);
    _drawLabel(canvas, 'Pt', Offset(cx, cy), color: colors.onPrimary, fontSize: 11);
    _drawLabel(canvas, 'NH₃', pts[0].translate(-18, 0), color: colors.secondary, fontSize: 10.5);
    _drawLabel(canvas, 'Cl⁻', pts[1].translate(16, 0), color: colors.error, fontSize: 10.5);
    _drawLabel(canvas, t > 0.55 ? 'NH₃ (cis!)' : 'Cl⁻ (labilised)', pts[2].translate(0, -14), color: t > 0.55 ? colors.secondary : colors.error, fontSize: 10.5);
    _drawLabel(canvas, 'Cl⁻', pts[3].translate(0, 14), color: colors.error, fontSize: 10.5);
    _drawLabel(canvas, 'Cl⁻ trans effect directs 2nd NH₃ cis', Offset(cx, size.height * 0.91), fontSize: 10.2);
  }

  void _paintCftShift(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.30;
    final flask = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, size.height * 0.52), width: 78, height: 84), const Radius.circular(20));
    final col = Color.lerp(const Color(0xFF7DD3FC), const Color(0xFF1D4ED8), t)!;
    canvas.drawRRect(flask, Paint()..color = col.withValues(alpha: 0.78));
    canvas.drawRRect(flask, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = colors.onSurfaceVariant);
    _drawLabel(canvas, t > 0.5 ? '[Cu(NH₃)₄]²⁺' : '[Cu(H₂O)₆]²⁺', Offset(cx, size.height * 0.90), fontSize: 10.2);
    // Right side: widening crystal field splitting gap Δ
    final gap = 22 + 46 * t;
    final rx = size.width * 0.70;
    final midY = size.height * 0.50;
    canvas.drawLine(Offset(rx - 30, midY - gap / 2), Offset(rx + 30, midY - gap / 2), Paint()..strokeWidth = 3..color = colors.primary);
    canvas.drawLine(Offset(rx - 30, midY + gap / 2), Offset(rx + 30, midY + gap / 2), Paint()..strokeWidth = 3..color = colors.secondary);
    _drawLabel(canvas, 'Δ ${t > 0.5 ? "larger!" : "smaller"}', Offset(rx, midY), color: colors.onSurface, fontSize: 11);
    _drawLabel(canvas, 'λ_abs shifts shorter → royal blue', Offset(rx, size.height * 0.90), fontSize: 9.8, color: colors.onSurfaceVariant);
  }

  void _paintMsIsotope(Canvas canvas, Size size, double t) {
    final baseY = size.height * 0.76;
    void pair(double cx, String label, double h2Ratio, Color col) {
      final h1 = 96.0;
      final h2 = h1 * (0.1 + (h2Ratio - 0.1) * t);
      canvas.drawLine(Offset(cx - 24, baseY), Offset(cx + 24, baseY), Paint()..strokeWidth = 1.6..color = colors.outline);
      canvas.drawLine(Offset(cx - 10, baseY), Offset(cx - 10, baseY - h1), Paint()..strokeWidth = 4..color = col);
      canvas.drawLine(Offset(cx + 10, baseY), Offset(cx + 10, baseY - h2), Paint()..strokeWidth = 4..color = col);
      _drawLabel(canvas, 'M', Offset(cx - 10, baseY + 12), fontSize: 10);
      _drawLabel(canvas, 'M+2', Offset(cx + 12, baseY + 12), fontSize: 10);
      _drawLabel(canvas, label, Offset(cx, size.height * 0.14), color: col, fontSize: 10.6);
    }
    pair(size.width * 0.28, '1× Cl (3 : 1)', 0.33, colors.secondary);
    pair(size.width * 0.72, '1× Br (1 : 1)', 0.97, colors.primary);
  }

  void _paintJCoupling(Canvas canvas, Size size, double t) {
    final baseY = size.height * 0.76;
    final leftX = 28.0;
    final rightX = size.width - 28.0;
    canvas.drawLine(Offset(leftX, baseY), Offset(rightX, baseY), Paint()..strokeWidth = 1.6..color = colors.outline);
    final jHz = 10.2 + (15.8 - 10.2) * t;
    final gap = 18 + 38 * t;
    final cx = size.width / 2;
    canvas.drawLine(Offset(cx - gap / 2, baseY), Offset(cx - gap / 2, baseY - 94), Paint()..strokeWidth = 3.2..color = colors.primary);
    canvas.drawLine(Offset(cx + gap / 2, baseY), Offset(cx + gap / 2, baseY - 94), Paint()..strokeWidth = 3.2..color = colors.primary);
    canvas.drawLine(Offset(cx - gap / 2, baseY - 106), Offset(cx + gap / 2, baseY - 106), Paint()..strokeWidth = 1.8..color = colors.tertiary);
    _drawLabel(canvas, '³J = ${jHz.toStringAsFixed(1)} Hz', Offset(cx, baseY - 120), color: colors.tertiary, fontSize: 11.5);
    _drawLabel(canvas, t > 0.5 ? 'trans (E) · φ = 180° (max overlap)' : 'cis (Z) · φ = 0° (narrow doublet)', Offset(cx, size.height * 0.91), color: colors.primary, fontSize: 10.5);
  }

  void _paintBvMigration(Canvas canvas, Size size, double t) {
    final cy = size.height * 0.55;
    final cCarb = Offset(size.width * 0.52, cy);
    final phX = size.width * (0.28 - 0.06 * t);
    final meX = size.width * 0.74;
    canvas.drawLine(Offset(cCarb.dx, cy), Offset(cCarb.dx, cy - 34), Paint()..strokeWidth = 2.6..color = colors.onSurface);
    _drawLabel(canvas, 'O', Offset(cCarb.dx, cy - 44), fontSize: 11);
    canvas.drawLine(Offset(cCarb.dx, cy), Offset(meX, cy), Paint()..strokeWidth = 2.6..color = colors.onSurface);
    _drawLabel(canvas, 'CH₃', Offset(meX + 14, cy), fontSize: 10.5);
    final oInsert = Offset.lerp(Offset(size.width * 0.36, size.height * 0.22), Offset(size.width * 0.37, cy), t)!;
    canvas.drawLine(Offset(phX + 16, cy), cCarb, Paint()..strokeWidth = 2.4..color = colors.outlineVariant);
    canvas.drawCircle(oInsert, 11, Paint()..color = colors.primary);
    _drawLabel(canvas, 'O', oInsert, color: colors.onPrimary, fontSize: 10.5);
    _drawLabel(canvas, 'Ph', Offset(phX, cy), color: colors.tertiary, fontSize: 12);
    _drawLabel(canvas, t > 0.6 ? 'Phenyl Acetate (Ph > Me!)' : 'mCPBA chooses Ph over Me', Offset(size.width / 2, size.height * 0.90), color: colors.primary, fontSize: 10.5);
  }

  void _paintMesoAnti(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.50;
    final cy = size.height * 0.52;
    // Mirror plane dashed line appearing as anti-addition completes
    if (t > 0.35) {
      for (var y = 26.0; y < size.height - 32; y += 12) {
        canvas.drawLine(Offset(cx, y), Offset(cx, y + 6), Paint()..strokeWidth = 1.6..color = colors.primary.withValues(alpha: ((t - 0.35) / 0.65).clamp(0.0, 1.0)));
      }
    }
    final c1 = Offset(cx - 28, cy);
    final c2 = Offset(cx + 28, cy);
    canvas.drawLine(c1, c2, Paint()..strokeWidth = 3..color = colors.onSurface);
    _drawLabel(canvas, 'Br', c1.translate(-22, -26 * t), color: colors.error, fontSize: 11);
    _drawLabel(canvas, 'Br', c2.translate(22, -26 * t), color: colors.error, fontSize: 11);
    _drawLabel(canvas, 'Me', c1.translate(-22, 26), color: colors.secondary, fontSize: 10.5);
    _drawLabel(canvas, 'Me', c2.translate(22, 26), color: colors.secondary, fontSize: 10.5);
    _drawLabel(canvas, t > 0.45 ? 'Internal mirror plane σ → achiral meso!' : 'Anti-opening of bromonium ion', Offset(cx, size.height * 0.90), color: colors.primary, fontSize: 10.5);
  }

  void _paintCommonIon(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.50;
    final beaker = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, size.height * 0.52), width: 120, height: 92), const Radius.circular(18));
    canvas.drawRRect(beaker, Paint()..color = colors.primary.withValues(alpha: 0.12));
    canvas.drawRRect(beaker, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.2..color = colors.onSurfaceVariant);
    // Precipitating white AgCl crystals accumulating at bottom
    final pile = (6 + 22 * t);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, size.height * 0.52 + 44 - pile / 2), width: 106, height: pile), const Radius.circular(10)),
      Paint()..color = const Color(0xFFE2E8F0).withValues(alpha: 0.90),
    );
    _drawLabel(canvas, t > 0.45 ? 'Q_sp > K_sp → AgCl(s) ↓' : 'Added Cl⁻ spikes Q_sp', Offset(cx, size.height * 0.14), color: colors.primary, fontSize: 10.8);
    _drawLabel(canvas, 'AgCl(s) ⇌ Ag⁺ + Cl⁻ (shifts left)', Offset(cx, size.height * 0.91), fontSize: 10.2);
  }

  void _paintHsabDuel(Canvas canvas, Size size, double t) {
    final cy = size.height * 0.50;
    final alPos = Offset.lerp(Offset(size.width * 0.22, cy - 28), Offset(size.width * 0.27, cy), t)!;
    final fPos = Offset.lerp(Offset(size.width * 0.44, cy + 24), Offset(size.width * 0.36, cy), t)!;
    final agPos = Offset.lerp(Offset(size.width * 0.60, cy + 24), Offset(size.width * 0.66, cy), t)!;
    final iPos = Offset.lerp(Offset(size.width * 0.80, cy - 24), Offset(size.width * 0.77, cy), t)!;

    // Hard pair (small tight circles)
    canvas.drawCircle(alPos, 15, Paint()..color = colors.primary);
    _drawLabel(canvas, 'Al³⁺', alPos, color: colors.onPrimary, fontSize: 9.5);
    canvas.drawCircle(fPos, 12, Paint()..color = colors.secondary);
    _drawLabel(canvas, 'F⁻', fPos, color: colors.onSecondary, fontSize: 9.5);

    // Soft pair (larger polarisable circles → yellow AgI)
    canvas.drawCircle(agPos, 19, Paint()..color = colors.tertiary);
    _drawLabel(canvas, 'Ag⁺', agPos, color: colors.onTertiary, fontSize: 10);
    canvas.drawCircle(iPos, 21, Paint()..color = Color.lerp(colors.surfaceContainerHighest, const Color(0xFFFACC15), t)!);
    _drawLabel(canvas, 'I⁻', iPos, color: Colors.black87, fontSize: 11);

    _drawLabel(canvas, 'Hard + Hard → [AlF₆]³⁻', Offset(size.width * 0.30, size.height * 0.86), color: colors.primary, fontSize: 10);
    _drawLabel(canvas, 'Soft + Soft → AgI(s) ↓', Offset(size.width * 0.71, size.height * 0.86), color: colors.tertiary, fontSize: 10);
  }

  void _paintJahnTeller(Canvas canvas, Size size, double t) {
    final cx = size.width * 0.50;
    final cy = size.height * 0.50;
    final eq = 46.0 - 6.0 * t;
    final ax = 46.0 + 28.0 * t;
    final line = Paint()..strokeWidth = 2.4..color = colors.onSurfaceVariant;
    canvas.drawLine(Offset(cx - eq, cy), Offset(cx + eq, cy), line);
    canvas.drawLine(Offset(cx, cy - ax), Offset(cx, cy + ax), Paint()..strokeWidth = 2.2..color = colors.tertiary);
    canvas.drawCircle(Offset(cx, cy), 14, Paint()..color = const Color(0xFF0284C7));
    _drawLabel(canvas, 'Cu²⁺', Offset(cx, cy), color: Colors.white, fontSize: 9.5);
    for (final p in [Offset(cx - eq, cy), Offset(cx + eq, cy)]) {
      canvas.drawCircle(p, 8, Paint()..color = colors.primary);
    }
    for (final p in [Offset(cx, cy - ax), Offset(cx, cy + ax)]) {
      canvas.drawCircle(p, 8, Paint()..color = colors.tertiary);
    }
    final axLen = (2.00 + 0.30 * t).toStringAsFixed(2);
    final eqLen = (2.00 - 0.03 * t).toStringAsFixed(2);
    _drawLabel(canvas, 'axial: $axLen Å (z-out)', Offset(cx + 68, cy - ax + 6), color: colors.tertiary, fontSize: 10);
    _drawLabel(canvas, 'eq: $eqLen Å', Offset(cx - 56, cy + 20), color: colors.primary, fontSize: 10);
    _drawLabel(canvas, 'd_z² (2 e⁻) shields axial ligands → longer bonds', Offset(cx, size.height * 0.92), fontSize: 10);
  }

  void _paintCoBackbond(Canvas canvas, Size size, double t) {
    final baseY = size.height * 0.72;
    final left = 34.0;
    final right = size.width - 34.0;
    canvas.drawLine(Offset(left, baseY), Offset(right, baseY), Paint()..strokeWidth = 1.6..color = colors.outline);
    final items = [
      (0.18, 'Free CO', '2143', 84.0, colors.outline),
      (0.50, 'Cr(CO)₆', '2000', 74.0, colors.secondary),
      (0.82, '[Fe(CO)₄]²⁻', '1790', 96.0, colors.primary),
    ];
    for (final (fx, label, cm, h, col) in items) {
      final x = size.width * fx;
      final activeH = fx == 0.82 ? h * (0.2 + 0.8 * t) : h;
      canvas.drawLine(Offset(x, baseY), Offset(x, baseY - activeH), Paint()..strokeWidth = 4.2..color = col);
      _drawLabel(canvas, '$cm cm⁻¹', Offset(x, baseY - activeH - 12), color: col, fontSize: 9.8);
      _drawLabel(canvas, label, Offset(x, baseY + 14), color: colors.onSurface, fontSize: 9.8);
    }
    _drawLabel(canvas, 'Higher − charge → more dπ → π* backbonding → weaker C≡O', Offset(size.width / 2, size.height * 0.12), color: colors.primary, fontSize: 9.8);
  }

  void _paintSpinCrossover(Canvas canvas, Size size, double t) {
    void panel(double cx, String title, double gap, String cfg, String mu, Color col) {
      final mid = size.height * 0.50;
      canvas.drawLine(Offset(cx - 32, mid - gap), Offset(cx + 32, mid - gap), Paint()..strokeWidth = 3..color = col);
      canvas.drawLine(Offset(cx - 32, mid + gap), Offset(cx + 32, mid + gap), Paint()..strokeWidth = 3..color = col);
      _drawLabel(canvas, 'eg', Offset(cx + 42, mid - gap), fontSize: 9.5, color: col);
      _drawLabel(canvas, 't₂g', Offset(cx + 44, mid + gap), fontSize: 9.5, color: col);
      _drawLabel(canvas, title, Offset(cx, size.height * 0.14), fontSize: 10.5, color: col);
      _drawLabel(canvas, '$cfg · $mu', Offset(cx, size.height * 0.88), fontSize: 9.6);
    }
    panel(size.width * 0.27, '[Fe(H₂O)₆]²⁺', 14 + 4 * (1 - t), 't₂g⁴ eg²', '4.9 BM', colors.tertiary);
    panel(size.width * 0.72, '[Fe(CN)₆]⁴⁻', 18 + 24 * t, 't₂g⁶ eg⁰', '0 BM', colors.primary);
  }

  void _paintKieDeuterium(Canvas canvas, Size size, double t) {
    final cy = size.height * 0.52;
    // Two race bars: C-H clears quickly; C-D lags ~6.5x behind
    final trackX = 76.0;
    final maxW = size.width - 108.0;
    final hW = maxW * t;
    final dW = maxW * (t / 6.5 * 2.2).clamp(0.0, 1.0);
    _drawLabel(canvas, 'C–H (k_H)', Offset(38, cy - 22), color: colors.primary, fontSize: 10.5);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(trackX, cy - 30, maxW, 18), const Radius.circular(9)), Paint()..color = colors.surfaceContainerHighest);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(trackX, cy - 30, math.max(12, hW), 18), const Radius.circular(9)), Paint()..color = colors.primary);

    _drawLabel(canvas, 'C–D (k_D)', Offset(38, cy + 20), color: colors.tertiary, fontSize: 10.5);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(trackX, cy + 12, maxW, 18), const Radius.circular(9)), Paint()..color = colors.surfaceContainerHighest);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(trackX, cy + 12, math.max(12, dW), 18), const Radius.circular(9)), Paint()..color = colors.tertiary);

    _drawLabel(canvas, 'Lower C–D zero-point energy → higher Ea → k_H/k_D ≈ 6.5', Offset(size.width / 2, size.height * 0.89), fontSize: 10);
  }

  void _paintNmrAnisotropy(Canvas canvas, Size size, double t) {
    final baseY = size.height * 0.72;
    canvas.drawLine(Offset(26, baseY), Offset(size.width - 26, baseY), Paint()..strokeWidth = 1.6..color = colors.outline);
    final markers = [
      (0.20, '–CHO\nδ 9.8', colors.error),
      (0.49, '=C–H\nδ 5.5', colors.tertiary),
      (0.80, '≡C–H\nδ 2.5', colors.primary),
    ];
    for (final (fx, label, col) in markers) {
      final x = size.width * fx;
      final h = 44.0 + 48.0 * (fx == 0.80 ? t : 1 - 0.15 * t);
      canvas.drawLine(Offset(x, baseY), Offset(x, baseY - h), Paint()..strokeWidth = 4..color = col);
      _drawLabel(canvas, label, Offset(x, baseY - h - 20), color: col, fontSize: 9.8);
    }
    _drawLabel(canvas, 'π-Cylinder shields ≡C–H (upfield!) · downfield ← 10 to 0 ppm → upfield', Offset(size.width / 2, size.height * 0.90), fontSize: 9.8, color: colors.onSurfaceVariant);
  }

  @override
  bool shouldRepaint(covariant _IntuitionMotionPainter oldDelegate) {
    return oldDelegate.scene != scene ||
        oldDelegate.progress != progress ||
        oldDelegate.colors != colors;
  }
}
