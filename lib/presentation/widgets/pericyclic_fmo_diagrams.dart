import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/services/pericyclic_intelligence.dart';

/// Interactive orbital-rotation diagram showing electrocyclic closure (Con vs Dis)
/// and exact terminal substituent outcome (cis vs trans).
class ElectrocyclicRotationCanvas extends StatelessWidget {
  const ElectrocyclicRotationCanvas({
    super.key,
    required this.result,
    required this.progress,
  });

  final ElectrocyclicStereoResult result;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 170,
      width: double.infinity,
      child: CustomPaint(
        painter: _ElectrocyclicPainter(
          result: result,
          progress: progress.clamp(0.0, 1.0),
          colors: colors,
        ),
      ),
    );
  }
}

class _ElectrocyclicPainter extends CustomPainter {
  const _ElectrocyclicPainter({
    required this.result,
    required this.progress,
    required this.colors,
  });

  final ElectrocyclicStereoResult result;
  final double progress;
  final ColorScheme colors;

  void _text(Canvas canvas, String s, Offset c, Color col, {double size = 11}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: col),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.56;
    final leftBase = Offset(cx - 46, cy + 16);
    final rightBase = Offset(cx + 46, cy + 16);
    final topL = Offset(cx - 32, cy - 26);
    final topR = Offset(cx + 32, cy - 26);

    final skel = Paint()
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = colors.onSurface;
    canvas.drawLine(leftBase, topL, skel);
    canvas.drawLine(topL, topR, skel);
    canvas.drawLine(topR, rightBase, skel);

    // Forming sigma bond between terminal carbons as progress approaches 1
    if (progress > 0.5) {
      final a = ((progress - 0.5) / 0.5).clamp(0.0, 1.0);
      canvas.drawLine(
        leftBase,
        rightBase,
        Paint()
          ..strokeWidth = 2.8
          ..color = colors.primary.withValues(alpha: a),
      );
    }

    // Rotate terminal p-orbitals: same direction for conrotatory, opposite for disrotatory
    final rotL = progress * math.pi * 0.48;
    final rotR = result.isConrotatory ? rotL : -rotL;
    final leftTopSign = result.electrons % 4 == 0 ? 1 : 1;
    final rightTopSign = result.isConrotatory ? -leftTopSign : leftTopSign;

    void drawOrbital(Offset center, double angle, int topSign, String label) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      final posPaint = Paint()..color = colors.primary.withValues(alpha: 0.88);
      final negPaint = Paint()..color = colors.outlineVariant.withValues(alpha: 0.9);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, -16), width: 14, height: 26),
        topSign > 0 ? posPaint : negPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, 16), width: 14, height: 26),
        topSign > 0 ? negPaint : posPaint,
      );
      canvas.restore();
      _text(canvas, label, center.translate(0, 44), colors.onSurfaceVariant, size: 10.2);
    }

    drawOrbital(leftBase, rotL, leftTopSign, 'C₁');
    drawOrbital(rightBase, rotR, rightTopSign, 'Cₙ');

    _text(
      canvas,
      '${result.modeName} (${result.symmetryElement})',
      Offset(cx, 18),
      colors.primary,
      size: 12,
    );
    _text(
      canvas,
      progress > 0.7 ? 'Constructive σ overlap → ${result.productLabel}' : 'Scrub to rotate terminal p-orbitals',
      Offset(cx, size.height - 12),
      colors.onSurfaceVariant,
      size: 10.5,
    );
  }

  @override
  bool shouldRepaint(covariant _ElectrocyclicPainter old) =>
      old.result != result || old.progress != progress || old.colors != colors;
}

/// Live FMO energy-gap & dominant interaction diagram for Diels–Alder reactions.
class DielsAlderFmoCanvas extends StatelessWidget {
  const DielsAlderFmoCanvas({super.key, required this.result});
  final DielsAlderFmoResult result;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 185,
      width: double.infinity,
      child: CustomPaint(
        painter: _DielsAlderFmoPainter(result: result, colors: colors),
      ),
    );
  }
}

class _DielsAlderFmoPainter extends CustomPainter {
  const _DielsAlderFmoPainter({required this.result, required this.colors});
  final DielsAlderFmoResult result;
  final ColorScheme colors;

  void _text(Canvas canvas, String s, Offset c, Color col, {double size = 10.5}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: col),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final leftX = size.width * 0.27;
    final rightX = size.width * 0.73;
    double yFor(double norm) => size.height - 34 - norm * (size.height - 70);

    final isInverse = result.demandType.contains('Inverse');

    void drawLevel(double cx, double norm, String label, Color color) {
      final y = yFor(norm);
      canvas.drawLine(
        Offset(cx - 38, y),
        Offset(cx + 38, y),
        Paint()..strokeWidth = 3.2..strokeCap = StrokeCap.round..color = color,
      );
      _text(canvas, label, Offset(cx, y - 12), color, size: 10);
    }

    drawLevel(leftX, result.dieneLumoEnergy, 'Diene LUMO', colors.tertiary);
    drawLevel(leftX, result.dieneHomoEnergy, 'Diene HOMO', colors.primary);
    drawLevel(rightX, result.dienophileLumoEnergy, 'Dienophile LUMO', colors.tertiary);
    drawLevel(rightX, result.dienophileHomoEnergy, 'Dienophile HOMO', colors.primary);

    // Highlight dominant narrowing interaction line
    final startPt = isInverse
        ? Offset(leftX + 38, yFor(result.dieneLumoEnergy))
        : Offset(leftX + 38, yFor(result.dieneHomoEnergy));
    final endPt = isInverse
        ? Offset(rightX - 38, yFor(result.dienophileHomoEnergy))
        : Offset(rightX - 38, yFor(result.dienophileLumoEnergy));
    canvas.drawLine(
      startPt,
      endPt,
      Paint()
        ..strokeWidth = 2.6
        ..color = colors.secondary,
    );
    _text(
      canvas,
      isInverse ? 'IEDDA\nΔE small!' : 'NEDDA\nDominant FMO',
      Offset(size.width / 2, (startPt.dy + endPt.dy) / 2 - 14),
      colors.secondary,
      size: 10,
    );
    _text(canvas, 'DIENE (4π)', Offset(leftX, size.height - 12), colors.onSurfaceVariant);
    _text(canvas, 'DIENOPHILE (2π)', Offset(rightX, size.height - 12), colors.onSurfaceVariant);
  }

  @override
  bool shouldRepaint(covariant _DielsAlderFmoPainter old) =>
      old.result != result || old.colors != colors;
}

/// Visualizes exact Hückel LCAO energy ladder + selected MO orbital coefficients.
class HuckelMoDiagramCanvas extends StatelessWidget {
  const HuckelMoDiagramCanvas({
    super.key,
    required this.result,
    required this.selectedLevelIndex,
  });

  final HuckelPolyeneResult result;
  final int selectedLevelIndex; // 1..N

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 196,
      width: double.infinity,
      child: CustomPaint(
        painter: _HuckelMoPainter(
          result: result,
          selectedLevelIndex: selectedLevelIndex,
          colors: colors,
        ),
      ),
    );
  }
}

class _HuckelMoPainter extends CustomPainter {
  const _HuckelMoPainter({
    required this.result,
    required this.selectedLevelIndex,
    required this.colors,
  });

  final HuckelPolyeneResult result;
  final int selectedLevelIndex;
  final ColorScheme colors;

  void _text(Canvas canvas, String s, Offset c, Color col, {double size = 10}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: col),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = result.carbons;
    final level = result.levels[(selectedLevelIndex - 1).clamp(0, n - 1)];

    // Left 32%: Energy Ladder (+2 beta at bottom, -2 beta at top)
    final ladderX = size.width * 0.16;
    for (final lvl in result.levels) {
      final y = size.height * 0.50 - lvl.energyBeta * (size.height * 0.17);
      final isSel = lvl.index == level.index;
      final lineCol = isSel
          ? colors.primary
          : (lvl.isHomo ? colors.secondary : (lvl.isLumo ? colors.tertiary : colors.outline));
      canvas.drawLine(
        Offset(ladderX - 24, y),
        Offset(ladderX + 24, y),
        Paint()..strokeWidth = isSel ? 3.4 : 1.8..color = lineCol,
      );
      if (lvl.electrons >= 1) {
        _text(canvas, lvl.electrons == 2 ? '↑↓' : '↑', Offset(ladderX, y - 8), lineCol, size: 10);
      }
      _text(canvas, 'Ψ${lvl.index}', Offset(ladderX - 36, y), lineCol, size: 9.5);
    }

    // Right 68%: Selected MO p-orbital phase & exact |c_r| magnitudes along chain
    final startX = size.width * 0.40;
    final endX = size.width - 26;
    final cy = size.height * 0.52;
    canvas.drawLine(
      Offset(startX, cy),
      Offset(endX, cy),
      Paint()..strokeWidth = 2.0..color = colors.outlineVariant,
    );

    final spacing = n > 1 ? (endX - startX) / (n - 1) : 0.0;
    for (var i = 0; i < n; i++) {
      final c = level.coefficients[i];
      final x = startX + i * spacing;
      final radius = (c.abs() * 44).clamp(4.0, 28.0);
      if (c.abs() < 0.01) {
        // Exact nodal atom!
        canvas.drawCircle(Offset(x, cy), 4, Paint()..color = colors.error);
        _text(canvas, 'node', Offset(x, cy - 18), colors.error, size: 9);
      } else {
        final topPaint = Paint()..color = (c > 0 ? colors.primary : colors.outlineVariant).withValues(alpha: 0.9);
        final botPaint = Paint()..color = (c > 0 ? colors.outlineVariant : colors.primary).withValues(alpha: 0.9);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x, cy - radius), width: radius * 0.95, height: radius * 1.65),
          topPaint,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x, cy + radius), width: radius * 0.95, height: radius * 1.65),
          botPaint,
        );
      }
      _text(canvas, 'C${i + 1}', Offset(x, size.height - 26), colors.onSurfaceVariant, size: 9.5);
      _text(canvas, c.toStringAsFixed(2), Offset(x, size.height - 12), colors.onSurface, size: 9);
    }

    final tag = level.isSomo ? 'SOMO' : (level.isHomo ? 'HOMO' : (level.isLumo ? 'LUMO' : 'MO'));
    _text(
      canvas,
      'Ψ${level.index} ($tag) · ${level.energyLabel} · ${level.nodes} node(s)',
      Offset(size.width * 0.66, 16),
      colors.primary,
      size: 10.6,
    );
  }

  @override
  bool shouldRepaint(covariant _HuckelMoPainter old) =>
      old.result != result ||
      old.selectedLevelIndex != selectedLevelIndex ||
      old.colors != colors;
}
