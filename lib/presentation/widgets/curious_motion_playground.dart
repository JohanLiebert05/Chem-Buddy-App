import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/utils/haptics.dart';
import '../../core/widgets/expressive_motion.dart';
import '../../data/services/organic_diagrams.dart';

/// Interactive motion-based molecular & mechanistic playground for Curious.
///
/// Settles automatically after a brief entrance sweep (so widget tests calling
/// `pumpAndSettle()` never hang on infinite tickers) while allowing students to
/// scrub reaction coordinates, dihedral angles, orbital twist angles, chair flips,
/// and delocalised pi clouds smoothly, or tap Play to animate.
class CuriousMotionPlayground extends StatefulWidget {
  const CuriousMotionPlayground({super.key, required this.diagramKey});

  final String diagramKey;

  static String badgeFor(String diagramKey) => switch (diagramKey) {
    'aromatic_cloud' || 'aromatic' => 'Interactive π-Cloud Lab',
    'orbitals' => 'Bond-Twist Simulator',
    'conformation' => '360° Newman Torsion',
    'chair' => '3D Chair-Flip Lab',
    'resonance' => 'Resonance Hybrid Blender',
    'sn2' || 'bromonium' || 'carbonyl' || 'e2' || 'acid' =>
      'Concerted Electron-Flow',
    'diels' || 'electrocyclic' || 'sigmatropic' => 'Pericyclic Orbital Motion',
    _ => 'Reaction Coordinate Stage',
  };

  @override
  State<CuriousMotionPlayground> createState() =>
      _CuriousMotionPlaygroundState();
}

class _CuriousMotionPlaygroundState extends State<CuriousMotionPlayground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int _lastHapticMilestone = -1;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
      value: 0.0,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 0.65;
      } else {
        _controller.animateTo(
          0.65,
          duration: const Duration(milliseconds: 850),
          curve: kExpressiveCurve,
        );
      }
    });
  }

  @override
  void didUpdateWidget(covariant CuriousMotionPlayground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.diagramKey != widget.diagramKey) {
      _controller.value = 0.65;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _replay() {
    AppHaptics.selection();
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() {
        _controller.value = _controller.value > 0.9 ? 0.25 : 1.0;
      });
      return;
    }
    _controller.forward(from: 0.0);
  }

  void _jumpTo(double target) {
    AppHaptics.selection();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = target;
      return;
    }
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 360),
      curve: kExpressiveCurve,
    );
  }

  void _onScrub(double v) {
    _controller.stop();
    _controller.value = v;
    final milestone = (v * 4).round();
    if (milestone != _lastHapticMilestone) {
      _lastHapticMilestone = milestone;
      AppHaptics.lightTap();
    }
  }

  List<(String, double)> _presetsFor(String key) => switch (key) {
    'aromatic_cloud' || 'aromatic' => const [
      ('6 p-Orbitals', 0.0),
      ('Kekulé Pairs', 0.45),
      ('Delocalised 6π', 1.0),
    ],
    'orbitals' => const [
      ('0° Planar (π max)', 0.0),
      ('45° Strained', 0.5),
      ('90° Broken π', 1.0),
    ],
    'conformation' => const [
      ('Eclipsed 0°', 0.0),
      ('Gauche 60°', 0.167),
      ('Anti 180°', 0.5),
      ('Gauche 300°', 0.833),
    ],
    'chair' => const [
      ('Chair 1 (Axial)', 0.0),
      ('Half-Chair ‡', 0.5),
      ('Chair 2 (Equatorial)', 1.0),
    ],
    'resonance' => const [
      ('Contributor A', 0.0),
      ('True Hybrid (1.5)', 0.5),
      ('Contributor B', 1.0),
    ],
    'sn2' || 'bromonium' || 'carbonyl' || 'e2' || 'acid' => const [
      ('Reactants', 0.0),
      ('Transition State ‡', 0.5),
      ('Products', 1.0),
    ],
    'diels' || 'electrocyclic' || 'sigmatropic' => const [
      ('Open π System', 0.0),
      ('6π Cyclic TS ‡', 0.5),
      ('Cycloadduct', 1.0),
    ],
    _ => const [
      ('Start', 0.0),
      ('Barrier / Int.', 0.5),
      ('Product', 1.0),
    ],
  };

  String _liveReadout(String key, double t) => switch (key) {
    'aromatic_cloud' || 'aromatic' => t < 0.3
        ? 'Basis: 6 aligned 2p_z orbitals'
        : t < 0.7
        ? 'Localised contributor view'
        : 'Delocalised 6π torus above & below plane',
    'orbitals' => () {
      final deg = (t * 90).round();
      final overlap = (math.cos(t * math.pi / 2) * 100).round().clamp(0, 100);
      final energy = (math.sin(t * math.pi / 2) * math.sin(t * math.pi / 2) * 264)
          .round();
      return 'Twist: $deg° · π-Overlap: $overlap% · +$energy kJ/mol';
    }(),
    'conformation' => () {
      final deg = (t * 360).round();
      final rad = t * 2 * math.pi;
      // Approximate butane torsion potential (kJ/mol)
      final e =
          9.5 * (1 + math.cos(rad)) / 2 * math.exp(-math.pow((t - 0.0) * 4, 2)) +
          9.5 *
              (1 + math.cos(rad)) /
              2 *
              math.exp(-math.pow((t - 1.0) * 4, 2)) +
          8.0 * (1 + math.cos(3 * rad)) / 2 +
          1.9 * (1 + math.cos(rad));
      final label = (deg <= 18 || deg >= 342)
          ? 'Syn-Eclipsed'
          : (deg >= 162 && deg <= 198)
          ? 'Anti-Staggered'
          : ((deg >= 45 && deg <= 75) || (deg >= 285 && deg <= 315))
          ? 'Gauche'
          : 'Torsion';
      return 'φ = $deg° ($label) · Strain ≈ ${e.clamp(0, 19).toStringAsFixed(1)} kJ/mol';
    }(),
    'chair' => t < 0.25
        ? 'Chair 1: Substituent is AXIAL (up)'
        : t > 0.75
        ? 'Chair 2: Substituent is EQUATORIAL (still up!)'
        : 'Ring-flip barrier ‡ (~45 kJ/mol)',
    'resonance' => () {
      final wB = t;
      final bo1 = (2.0 - wB).toStringAsFixed(2);
      final bo2 = (1.0 + wB).toStringAsFixed(2);
      return (t - 0.5).abs() < 0.14
          ? 'True Hybrid · Both C–O bond orders = 1.50 · δ⁻ = −0.50 each'
          : 'Bookkeeping view · C–O¹: $bo1 · C–O²: $bo2';
    }(),
    'sn2' => t < 0.25
        ? 'Backside approach (180° to C–Br σ*)'
        : t > 0.75
        ? 'Walden inversion complete · Br⁻ departed'
        : 'Pentacoordinate TS ‡ · Planar CH₃ umbrella',
    'carbonyl' => t < 0.25
        ? 'Bürgi–Dunitz approach (~107° to C=O)'
        : t > 0.75
        ? 'sp³ Tetrahedral alkoxide intermediate'
        : 'π*C=O population · C=O lengthening ‡',
    _ => 'Progress: ${(t * 100).round()}% along coordinate',
  };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final key = widget.diagramKey;
    final presets = _presetsFor(key);
    final diagramMeta = organicDiagrams[key];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.4),
          width: 0.8,
        ),
      ),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value.clamp(0.0, 1.0);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.secondaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.motion_photos_on_rounded,
                            size: 13,
                            color: colors.onSecondaryContainer,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              CuriousMotionPlayground.badgeFor(key),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: colors.onSecondaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SpringPress(
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: _replay,
                      icon: Icon(
                        _controller.isAnimating
                            ? Icons.replay_rounded
                            : Icons.play_arrow_rounded,
                        size: 16,
                      ),
                      label: Text(
                        _controller.isAnimating ? 'Replay' : 'Animate',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              RepaintBoundary(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 205,
                    width: double.infinity,
                    color: colors.surfaceContainerLow,
                    child: CustomPaint(
                      painter: _CuriousMotionPainter(
                        diagramKey: key,
                        t: t,
                        ink: colors.onSurface,
                        muted: colors.onSurfaceVariant,
                        primary: colors.primary,
                        tertiary: colors.tertiary,
                        track: colors.surfaceContainerHighest,
                        title: diagramMeta?.title ?? '',
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _liveReadout(key, t),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 5,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 8,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 16,
                  ),
                ),
                child: Slider(
                  value: t,
                  onChanged: _onScrub,
                ),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in presets)
                    SpringPress(
                      child: Material(
                        color: (t - preset.$2).abs() < 0.11
                            ? colors.secondaryContainer
                            : colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => _jumpTo(preset.$2),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            child: Text(
                              preset.$1,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: (t - preset.$2).abs() < 0.11
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: (t - preset.$2).abs() < 0.11
                                    ? colors.onSecondaryContainer
                                    : colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CuriousMotionPainter extends CustomPainter {
  _CuriousMotionPainter({
    required this.diagramKey,
    required this.t,
    required this.ink,
    required this.muted,
    required this.primary,
    required this.tertiary,
    required this.track,
    required this.title,
  });

  final String diagramKey;
  final double t;
  final Color ink;
  final Color muted;
  final Color primary;
  final Color tertiary;
  final Color track;
  final String title;

  @override
  void paint(Canvas canvas, Size size) {
    switch (diagramKey) {
      case 'aromatic_cloud':
      case 'aromatic':
        _paintAromaticCloud(canvas, size);
      case 'orbitals':
        _paintDoubleBondTwist(canvas, size);
      case 'conformation':
        _paintNewmanTorsion(canvas, size);
      case 'chair':
        _paintChairFlip(canvas, size);
      case 'resonance':
        _paintResonanceBlender(canvas, size);
      case 'sn2':
      case 'bromonium':
      case 'carbonyl':
      case 'e2':
      case 'acid':
        _paintConcertedFlow(canvas, size);
      case 'diels':
      case 'electrocyclic':
      case 'sigmatropic':
        _paintPericyclic(canvas, size);
      default:
        _paintEnergyCoordinate(canvas, size);
    }
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset center, {
    double fontSize = 12.5,
    FontWeight weight = FontWeight.w600,
    Color? color,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: weight,
          color: color ?? ink,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  void _paintAromaticCloud(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final rx = math.min(size.width * 0.30, 108.0);
    final ry = 28.0;

    final pts = List<Offset>.generate(6, (i) {
      final a = -math.pi / 2 + i * math.pi / 3;
      return Offset(cx + rx * math.cos(a), cy + ry * math.sin(a));
    });

    final deloc = ((t - 0.35) / 0.65).clamp(0.0, 1.0);
    final pLobeAlpha = (1.0 - deloc * 0.65).clamp(0.2, 1.0);

    // Lower delocalised torus
    if (deloc > 0.01) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, cy + 38),
          width: rx * 2.15,
          height: 36 + 8 * deloc,
        ),
        Paint()..color = tertiary.withValues(alpha: 0.22 * deloc),
      );
    }

    // Individual 2p_z lobes on the 6 carbons
    for (final p in pts) {
      canvas.drawOval(
        Rect.fromCenter(
          center: p + const Offset(0, -24),
          width: 20 + 14 * deloc,
          height: 34,
        ),
        Paint()..color = primary.withValues(alpha: 0.24 * pLobeAlpha),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: p + const Offset(0, 24),
          width: 18 + 14 * deloc,
          height: 32,
        ),
        Paint()
          ..color = tertiary.withValues(alpha: 0.18 * pLobeAlpha)
          ..style = PaintingStyle.fill,
      );
    }

    // Sigma hexagon ring
    final ringPath = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (var i = 1; i < 6; i++) {
      ringPath.lineTo(pts[i].dx, pts[i].dy);
    }
    ringPath.close();
    canvas.drawPath(
      ringPath,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );

    // Kekulé localised pi bars in middle regime
    final kekule = (1.0 - ((t - 0.45).abs() / 0.35)).clamp(0.0, 1.0);
    if (kekule > 0.05) {
      final piPaint = Paint()
        ..color = primary.withValues(alpha: 0.7 * kekule)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      for (final idx in const [0, 2, 4]) {
        final a = Offset.lerp(pts[idx], Offset(cx, cy), 0.18)!;
        final b = Offset.lerp(pts[(idx + 1) % 6], Offset(cx, cy), 0.18)!;
        canvas.drawLine(a, b, piPaint);
      }
    }

    // Upper delocalised torus
    if (deloc > 0.01) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, cy - 38),
          width: rx * 2.15,
          height: 38 + 8 * deloc,
        ),
        Paint()..color = primary.withValues(alpha: 0.28 * deloc),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, cy - 38),
          width: rx * 1.5,
          height: 20,
        ),
        Paint()
          ..color = primary.withValues(alpha: 0.55 * deloc)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    for (final p in pts) {
      canvas.drawCircle(p, 4.0, Paint()..color = ink);
    }
  }

  void _paintDoubleBondTwist(Canvas canvas, Size size) {
    final leftC = Offset(size.width * 0.30, size.height * 0.54);
    final rightC = Offset(size.width * 0.62, size.height * 0.54);
    final angle = t * math.pi / 2; // 0 -> 90 deg
    final overlap = math.cos(angle).clamp(0.0, 1.0);

    // Sigma bond
    canvas.drawLine(
      leftC,
      rightC,
      Paint()
        ..color = ink
        ..strokeWidth = 3.0,
    );

    // Pi overlap bridge (fades as twist approaches 90 deg)
    if (overlap > 0.04) {
      final bridgePaint = Paint()
        ..color = primary.withValues(alpha: 0.24 * overlap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromPoints(
            leftC + const Offset(0, -48),
            rightC + const Offset(0, -14),
          ),
          const Radius.circular(14),
        ),
        bridgePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromPoints(
            leftC + const Offset(0, 14),
            rightC + const Offset(0, 48),
          ),
          const Radius.circular(14),
        ),
        bridgePaint,
      );
    }

    // Fixed left p-orbital (vertical)
    _drawPOrbital(canvas, leftC, 0.0);
    // Rotating right p-orbital
    _drawPOrbital(canvas, rightC, angle);

    canvas.drawCircle(leftC, 11, Paint()..color = track);
    canvas.drawCircle(rightC, 11, Paint()..color = track);
    _drawLabel(canvas, 'C', leftC, fontSize: 12, weight: FontWeight.w700);
    _drawLabel(canvas, 'C', rightC, fontSize: 12, weight: FontWeight.w700);

    // Live vertical energy gauge on right
    final barX = size.width * 0.85;
    const topY = 30.0;
    final botY = size.height - 28;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(barX - 7, topY, barX + 7, botY),
        const Radius.circular(7),
      ),
      Paint()..color = track,
    );
    final eFrac = math.sin(angle) * math.sin(angle);
    final fillTop = botY - (botY - topY) * (0.08 + 0.92 * eFrac);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(barX - 7, fillTop, barX + 7, botY),
        const Radius.circular(7),
      ),
      Paint()..color = Color.lerp(primary, tertiary, eFrac)!,
    );
    _drawLabel(
      canvas,
      'E',
      Offset(barX, topY - 12),
      fontSize: 11,
      color: muted,
    );
  }

  void _drawPOrbital(Canvas canvas, Offset c, double tilt) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(tilt);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -32), width: 26, height: 46),
      Paint()..color = primary.withValues(alpha: 0.42),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 32), width: 26, height: 46),
      Paint()
        ..color = primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.restore();
  }

  void _paintNewmanTorsion(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.34, size.height * 0.52);
    const r = 38.0;
    final dihedral = t * 2 * math.pi;

    // Back carbon substituents (fixed at -90, 30, 150 deg -> CH3 at top -90)
    const backAngles = [-math.pi / 2, math.pi / 6, 5 * math.pi / 6];
    const backLabels = ['CH₃', 'H', 'H'];
    for (var i = 0; i < 3; i++) {
      final a = backAngles[i];
      final p1 = center + Offset(r * math.cos(a), r * math.sin(a));
      final p2 = center + Offset((r + 24) * math.cos(a), (r + 24) * math.sin(a));
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = muted
          ..strokeWidth = 2.4,
      );
      _drawLabel(
        canvas,
        backLabels[i],
        center + Offset((r + 37) * math.cos(a), (r + 37) * math.sin(a)),
        fontSize: 11.5,
        color: i == 0 ? tertiary : muted,
      );
    }

    // Back carbon circle
    canvas.drawCircle(center, r, Paint()..color = track);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    // Front carbon substituents rotating by dihedral
    for (var i = 0; i < 3; i++) {
      final a = -math.pi / 2 + dihedral + i * (2 * math.pi / 3);
      final p2 =
          center + Offset((r + 22) * math.cos(a), (r + 22) * math.sin(a));
      canvas.drawLine(
        center,
        p2,
        Paint()
          ..color = i == 0 ? primary : ink
          ..strokeWidth = i == 0 ? 3.2 : 2.4,
      );
      _drawLabel(
        canvas,
        backLabels[i],
        center + Offset((r + 36) * math.cos(a), (r + 36) * math.sin(a)),
        fontSize: 11.5,
        weight: FontWeight.w700,
        color: i == 0 ? primary : ink,
      );
    }
    canvas.drawCircle(center, 4.5, Paint()..color = primary);

    // Mini torsion energy curve on right half
    final plotLeft = size.width * 0.62;
    final plotRight = size.width - 18;
    const plotTop = 36.0;
    final plotBot = size.height - 34;
    final path = Path();
    double energyAt(double u) {
      final rad = u * 2 * math.pi;
      return (0.55 * (1 + math.cos(3 * rad)) / 2 +
              0.45 * (1 + math.cos(rad)) / 2)
          .clamp(0.0, 1.0);
    }

    for (var s = 0; s <= 48; s++) {
      final u = s / 48.0;
      final x = plotLeft + (plotRight - plotLeft) * u;
      final y = plotBot - (plotBot - plotTop) * energyAt(u);
      if (s == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = primary.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    final dotX = plotLeft + (plotRight - plotLeft) * t;
    final dotY = plotBot - (plotBot - plotTop) * energyAt(t);
    canvas.drawCircle(Offset(dotX, dotY), 6, Paint()..color = primary);
    _drawLabel(
      canvas,
      'Torsion E(φ)',
      Offset((plotLeft + plotRight) / 2, plotBot + 16),
      fontSize: 11,
      color: muted,
    );
  }

  void _paintChairFlip(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.56;
    // Interpolate Chair 1 -> Half-chair -> Chair 2
    final s = 1.0 - 2.0 * t; // +1 (Chair 1) -> 0 (planar/boat TS) -> -1 (Chair 2)

    final c1 = Offset(cx - 105, cy + 20 * s);
    final c2 = Offset(cx - 42, cy - 22 * s - 14);
    final c3 = Offset(cx + 42, cy + 12 * s - 14);
    final c4 = Offset(cx + 105, cy - 20 * s);
    final c5 = Offset(cx + 42, cy + 22 * s + 18);
    final c6 = Offset(cx - 42, cy - 12 * s + 18);
    final ring = [c1, c2, c3, c4, c5, c6];

    final path = Path()..moveTo(ring[0].dx, ring[0].dy);
    for (var i = 1; i < 6; i++) {
      path.lineTo(ring[i].dx, ring[i].dy);
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeJoin = StrokeJoin.round,
    );

    // Highlighted "UP" substituent on C2: axial when s=+1, equatorial when s=-1
    final subEnd = Offset.lerp(
      c2 + const Offset(0, -54), // Axial straight up in Chair 1
      c2 + const Offset(-52, -22), // Equatorial up-outward in Chair 2
      t,
    )!;
    canvas.drawLine(
      c2,
      subEnd,
      Paint()
        ..color = primary
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(subEnd, 13, Paint()..color = primary);
    _drawLabel(
      canvas,
      'CH₃',
      subEnd,
      fontSize: 10,
      weight: FontWeight.w800,
      color: Colors.white,
    );
    _drawLabel(
      canvas,
      t < 0.35
          ? 'AXIAL (up)'
          : t > 0.65
          ? 'EQUATORIAL (up)'
          : 'RING FLIP ‡',
      Offset(cx, 24),
      fontSize: 12,
      weight: FontWeight.w700,
      color: primary,
    );
  }

  void _paintResonanceBlender(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.56);
    final o1 = c + const Offset(-68, -46);
    final o2 = c + const Offset(68, -46);
    final me = c + const Offset(0, 56);

    // Sigma framework
    final sigma = Paint()
      ..color = ink
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(c, o1, sigma);
    canvas.drawLine(c, o2, sigma);
    canvas.drawLine(c, me, sigma);

    // Pi bond weight shifts smoothly from C-O1 (t=0) to 50/50 delocalised (t=0.5) to C-O2 (t=1)
    final w1 = (1.0 - t).clamp(0.0, 1.0);
    final w2 = t.clamp(0.0, 1.0);

    if (w1 > 0.04) {
      canvas.drawLine(
        c + const Offset(-7, -11),
        o1 + const Offset(7, 3),
        Paint()
          ..color = primary.withValues(alpha: 0.25 + 0.75 * w1)
          ..strokeWidth = 3.0 * w1 + 1.0,
      );
    }
    if (w2 > 0.04) {
      canvas.drawLine(
        c + const Offset(7, -11),
        o2 + const Offset(-7, 3),
        Paint()
          ..color = primary.withValues(alpha: 0.25 + 0.75 * w2)
          ..strokeWidth = 3.0 * w2 + 1.0,
      );
    }

    // Charge halos on O1 and O2
    canvas.drawCircle(
      o1,
      16 + 7 * w2,
      Paint()..color = tertiary.withValues(alpha: 0.12 + 0.22 * w2),
    );
    canvas.drawCircle(
      o2,
      16 + 7 * w1,
      Paint()..color = tertiary.withValues(alpha: 0.12 + 0.22 * w1),
    );

    _drawLabel(canvas, 'C', c, fontSize: 13, weight: FontWeight.w700);
    _drawLabel(
      canvas,
      'O (δ⁻ ${(w2).toStringAsFixed(2)})',
      o1 + const Offset(-10, -14),
      fontSize: 11.5,
      color: primary,
    );
    _drawLabel(
      canvas,
      'O (δ⁻ ${(w1).toStringAsFixed(2)})',
      o2 + const Offset(10, -14),
      fontSize: 11.5,
      color: primary,
    );
    _drawLabel(canvas, 'CH₃', me + const Offset(0, 14), fontSize: 12);
  }

  void _paintConcertedFlow(Canvas canvas, Size size) {
    final c = Offset(size.width * 0.50, size.height * 0.54);
    final nuX = Offset.lerp(
      Offset(size.width * 0.15, c.dy),
      Offset(c.dx - 54, c.dy),
      t,
    )!;
    final lgX = Offset.lerp(
      Offset(c.dx + 54, c.dy),
      Offset(size.width * 0.86, c.dy),
      t,
    )!;

    // Umbrella C-H inversion (tilts right at t=0, planar vertical at t=0.5, tilts left at t=1)
    final tilt = (1.0 - 2.0 * t) * 20.0;
    final hTop = c + Offset(tilt, -46);
    final hBot1 = c + Offset(tilt * 0.85, 42);
    final hBot2 = c + Offset(tilt * 1.1, 24);
    final chPaint = Paint()
      ..color = ink
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(c, hTop, chPaint);
    canvas.drawLine(c, hBot1, chPaint);
    canvas.drawLine(c, hBot2, chPaint);

    // Forming Nu...C bond
    if (t > 0.05) {
      canvas.drawLine(
        nuX + const Offset(18, 0),
        c - const Offset(12, 0),
        Paint()
          ..color = primary.withValues(alpha: (0.2 + 0.8 * t).clamp(0.0, 1.0))
          ..strokeWidth = 1.4 + 2.2 * t,
      );
    }
    // Breaking C...LG bond
    if (t < 0.95) {
      canvas.drawLine(
        c + const Offset(12, 0),
        lgX - const Offset(18, 0),
        Paint()
          ..color = tertiary.withValues(
            alpha: (1.0 - 0.8 * t).clamp(0.15, 1.0),
          )
          ..strokeWidth = 3.6 - 2.2 * t,
      );
    }

    // Progressive curved electron-pair arrow while approaching TS
    if (t < 0.85) {
      final arrowOpacity = (1.0 - (t - 0.45).abs() * 1.6).clamp(0.25, 0.95);
      final p = Path()
        ..moveTo(nuX.dx + 8, nuX.dy - 14)
        ..quadraticBezierTo((nuX.dx + c.dx) / 2, c.dy - 58, c.dx - 10, c.dy - 14);
      canvas.drawPath(
        p,
        Paint()
          ..color = primary.withValues(alpha: arrowOpacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }

    _drawLabel(
      canvas,
      diagramKey == 'carbonyl' ? 'Nu⁻' : 'HO⁻',
      nuX,
      fontSize: 13,
      weight: FontWeight.w700,
      color: primary,
    );
    _drawLabel(canvas, 'C', c, fontSize: 13.5, weight: FontWeight.w800);
    _drawLabel(
      canvas,
      diagramKey == 'acid' ? 'Cl⁻' : 'Br⁻',
      lgX,
      fontSize: 13,
      weight: FontWeight.w700,
      color: tertiary,
    );
    _drawLabel(canvas, 'H', hTop + const Offset(0, -10), fontSize: 11);
    _drawLabel(canvas, 'H', hBot1 + const Offset(0, 11), fontSize: 11);
  }

  void _paintPericyclic(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.52;
    final gap = 36.0 * (1.0 - t);

    // Diene left half
    final d1 = Offset(cx - 26 - gap, cy - 44);
    final d2 = Offset(cx - 72 - gap * 0.4, cy - 22);
    final d3 = Offset(cx - 72 - gap * 0.4, cy + 22);
    final d4 = Offset(cx - 26 - gap, cy + 44);
    // Dienophile right half approaching
    final p1 = Offset(cx + 26 + gap, cy - 32);
    final p2 = Offset(cx + 26 + gap, cy + 32);

    final bond = Paint()
      ..color = ink
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(d1, d2, bond);
    canvas.drawLine(d2, d3, bond);
    canvas.drawLine(d3, d4, bond);
    canvas.drawLine(p1, p2, bond);

    // Shifting pi bonds: fade old pi on d1-d2, d3-d4, p1-p2; fade in new pi on d2-d3
    final oldPi = Paint()
      ..color = primary.withValues(alpha: (1.0 - t).clamp(0.0, 1.0))
      ..strokeWidth = 2.2;
    if (t < 0.95) {
      canvas.drawLine(d1 + const Offset(-4, 6), d2 + const Offset(6, 4), oldPi);
      canvas.drawLine(
        d3 + const Offset(6, -4),
        d4 + const Offset(-4, -6),
        oldPi,
      );
      canvas.drawLine(p1 + const Offset(-7, 0), p2 + const Offset(-7, 0), oldPi);
    }
    if (t > 0.05) {
      final newPi = Paint()
        ..color = primary.withValues(alpha: t)
        ..strokeWidth = 2.4;
      canvas.drawLine(
        d2 + const Offset(8, 2),
        d3 + const Offset(8, -2),
        newPi,
      );
      // Forming two new sigma bonds
      final forming = Paint()
        ..color = tertiary.withValues(alpha: 0.25 + 0.75 * t)
        ..strokeWidth = 1.4 + 2.0 * t;
      canvas.drawLine(d1, p1, forming);
      canvas.drawLine(d4, p2, forming);
    }
    _drawLabel(
      canvas,
      t < 0.3
          ? '4π Diene + 2π Dienophile'
          : t > 0.75
          ? 'Cyclohexene Adduct (2 new σ bonds)'
          : 'Concerted 6π Aromatic TS ‡',
      Offset(cx, size.height - 18),
      fontSize: 11.5,
      color: primary,
    );
  }

  void _paintEnergyCoordinate(Canvas canvas, Size size) {
    const left = 32.0;
    final right = size.width - 28;
    const top = 34.0;
    final bot = size.height - 34;

    double profile(double u) {
      // Smooth two-hump reaction coordinate curve
      final ts1 = 0.86 * math.exp(-math.pow((u - 0.30) / 0.13, 2));
      final well = -0.22 * math.exp(-math.pow((u - 0.52) / 0.11, 2));
      final ts2 = 0.68 * math.exp(-math.pow((u - 0.72) / 0.13, 2));
      final base = 0.28 * (1.0 - u) + 0.12 * u;
      return (base + ts1 + well + ts2).clamp(0.08, 0.95);
    }

    // Axes
    final axis = Paint()
      ..color = muted.withValues(alpha: 0.4)
      ..strokeWidth = 1.4;
    canvas.drawLine(Offset(left, top - 6), Offset(left, bot), axis);
    canvas.drawLine(Offset(left, bot), Offset(right, bot), axis);

    final path = Path();
    final activePath = Path();
    for (var i = 0; i <= 64; i++) {
      final u = i / 64.0;
      final x = left + (right - left) * u;
      final y = bot - (bot - top) * profile(u);
      if (i == 0) {
        path.moveTo(x, y);
        activePath.moveTo(x, y);
      } else {
        path.lineTo(x, y);
        if (u <= t) activePath.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = muted.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );
    canvas.drawPath(
      activePath,
      Paint()
        ..color = primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round,
    );

    final bx = left + (right - left) * t;
    final by = bot - (bot - top) * profile(t);
    canvas.drawCircle(
      Offset(bx, by),
      12,
      Paint()..color = primary.withValues(alpha: 0.22),
    );
    canvas.drawCircle(Offset(bx, by), 6.5, Paint()..color = primary);

    _drawLabel(
      canvas,
      'TS₁‡',
      Offset(left + (right - left) * 0.30, top - 4),
      fontSize: 11,
      color: muted,
    );
    _drawLabel(
      canvas,
      'Int.',
      Offset(left + (right - left) * 0.52, bot - (bot - top) * 0.22),
      fontSize: 11,
      color: tertiary,
    );
    _drawLabel(
      canvas,
      'TS₂‡',
      Offset(left + (right - left) * 0.72, top + 12),
      fontSize: 11,
      color: muted,
    );
    if (title.isNotEmpty) {
      _drawLabel(
        canvas,
        title,
        Offset((left + right) / 2, bot + 16),
        fontSize: 11.5,
        color: muted,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CuriousMotionPainter old) =>
      old.t != t ||
      old.diagramKey != diagramKey ||
      old.primary != primary ||
      old.ink != ink;
}
