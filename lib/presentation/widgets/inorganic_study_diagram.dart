import 'package:flutter/material.dart';

/// Clean offline theme-adaptive scientific schematics for Basics of Inorganic Chemistry.
class InorganicStudyDiagram extends StatelessWidget {
  const InorganicStudyDiagram({
    super.key,
    required this.kind,
    this.height = 152,
  });

  final String kind;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: CustomPaint(
        painter: _InorganicDiagramPainter(kind: kind, colors: colors),
      ),
    );
  }
}

class _InorganicDiagramPainter extends CustomPainter {
  const _InorganicDiagramPainter({required this.kind, required this.colors});

  final String kind;
  final ColorScheme colors;

  void _label(Canvas c, String text, Offset pos, {Color? color, double size = 10.5}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color ?? colors.onSurface,
          fontSize: size,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    tp.paint(c, pos - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = colors.primary;

    switch (kind) {
      case 'orbital':
        // p/d nodal lobes schematic
        canvas.drawLine(Offset(cx - 80, cy), Offset(cx + 80, cy), Paint()..color = colors.outlineVariant..strokeWidth = 1.2);
        canvas.drawLine(Offset(cx, cy - 52), Offset(cx, cy + 52), Paint()..color = colors.outlineVariant..strokeWidth = 1.2);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx - 32, cy), width: 52, height: 28), Paint()..color = colors.primary.withValues(alpha: 0.25));
        canvas.drawOval(Rect.fromCenter(center: Offset(cx - 32, cy), width: 52, height: 28), stroke);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx + 32, cy), width: 52, height: 28), Paint()..color = colors.tertiary.withValues(alpha: 0.25));
        canvas.drawOval(Rect.fromCenter(center: Offset(cx + 32, cy), width: 52, height: 28), Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = colors.tertiary);
        _label(canvas, '+', Offset(cx - 32, cy), color: colors.primary, size: 13);
        _label(canvas, '−', Offset(cx + 32, cy), color: colors.tertiary, size: 13);
        _label(canvas, 'Nodal plane · Radial = n−l−1 · Angular = l', Offset(cx, size.height - 16), color: colors.onSurfaceVariant, size: 9.8);
      case 'vsepr':
        // Trigonal bipyramidal / Bent's rule motif
        final pts = [
          Offset(cx, cy - 42),
          Offset(cx, cy + 42),
          Offset(cx - 48, cy),
          Offset(cx + 38, cy - 12),
          Offset(cx + 28, cy + 18),
        ];
        for (final p in pts) {
          canvas.drawLine(Offset(cx, cy), p, Paint()..color = colors.onSurfaceVariant..strokeWidth = 2);
          canvas.drawCircle(p, 7, Paint()..color = colors.secondary);
        }
        canvas.drawCircle(Offset(cx, cy), 11, Paint()..color = colors.primary);
        _label(canvas, 'A', Offset(cx, cy), color: colors.onPrimary, size: 10);
        _label(canvas, 'axial (p-rich)', Offset(cx + 58, cy - 38), color: colors.secondary, size: 9.5);
        _label(canvas, 'eq (s-rich / lp)', Offset(cx - 86, cy + 18), color: colors.primary, size: 9.5);
        _label(canvas, 'VSEPR & Bent’s Rule Geometry', Offset(cx, size.height - 14), color: colors.onSurfaceVariant, size: 9.8);
      case 'cft':
        // Octahedral t2g vs eg splitting
        final mid = cy + 2;
        canvas.drawLine(Offset(cx - 105, mid), Offset(cx - 60, mid), Paint()..color = colors.outline..strokeWidth = 2.4);
        _label(canvas, 'free ion', Offset(cx - 82, mid + 14), color: colors.onSurfaceVariant, size: 9);
        // eg (+0.6)
        canvas.drawLine(Offset(cx + 15, mid - 34), Offset(cx + 45, mid - 34), Paint()..color = colors.tertiary..strokeWidth = 3);
        canvas.drawLine(Offset(cx + 55, mid - 34), Offset(cx + 85, mid - 34), Paint()..color = colors.tertiary..strokeWidth = 3);
        _label(canvas, 'e_g  (+0.6 Δ_o)', Offset(cx + 50, mid - 49), color: colors.tertiary, size: 9.5);
        // t2g (-0.4)
        for (final dx in [5.0, 35.0, 65.0]) {
          canvas.drawLine(Offset(cx + dx, mid + 24), Offset(cx + dx + 22, mid + 24), Paint()..color = colors.primary..strokeWidth = 3);
        }
        _label(canvas, 't₂g  (−0.4 Δ_o)', Offset(cx + 46, mid + 39), color: colors.primary, size: 9.5);
        canvas.drawLine(Offset(cx - 60, mid), Offset(cx + 15, mid - 34), Paint()..color = colors.outlineVariant..strokeWidth = 1.2);
        canvas.drawLine(Offset(cx - 60, mid), Offset(cx + 5, mid + 24), Paint()..color = colors.outlineVariant..strokeWidth = 1.2);
        _label(canvas, 'Δ_o', Offset(cx - 14, mid - 4), color: colors.onSurface, size: 10.5);
        _label(canvas, 'Octahedral Crystal Field Splitting', Offset(cx, size.height - 13), color: colors.onSurfaceVariant, size: 9.8);
      case 'redox':
        // Frost diagram V-shaped valley schematic
        final origin = Offset(44, size.height - 34);
        canvas.drawLine(origin, Offset(size.width - 30, origin.dy), Paint()..color = colors.outline..strokeWidth = 1.5);
        canvas.drawLine(origin, Offset(origin.dx, 22), Paint()..color = colors.outline..strokeWidth = 1.5);
        final path = Path()
          ..moveTo(64, 52)
          ..lineTo(120, 96)
          ..lineTo(175, 58)
          ..lineTo(235, 36);
        canvas.drawPath(path, stroke);
        for (final p in [const Offset(64, 52), const Offset(120, 96), const Offset(175, 58), const Offset(235, 36)]) {
          canvas.drawCircle(p, 4.5, Paint()..color = colors.primary);
        }
        _label(canvas, 'Valley = stable', Offset(120, 110), color: colors.primary, size: 9.2);
        _label(canvas, 'Peak = disproportionates', Offset(185, 42), color: colors.tertiary, size: 9.0);
        _label(canvas, 'Frost Diagram (nE° vs Oxidation State)', Offset(cx, size.height - 13), color: colors.onSurfaceVariant, size: 9.6);
      case 'coordination':
        // Octahedron diamond silhouette
        final top = Offset(cx, cy - 42);
        final bot = Offset(cx, cy + 42);
        final l = Offset(cx - 56, cy);
        final r = Offset(cx + 56, cy);
        final sq = Path()..moveTo(cx - 56, cy)..lineTo(cx, cy - 16)..lineTo(cx + 56, cy)..lineTo(cx, cy + 16)..close();
        canvas.drawPath(sq, Paint()..color = colors.primary.withValues(alpha: 0.12));
        canvas.drawPath(sq, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = colors.primary);
        for (final p in [top, bot, l, r]) {
          canvas.drawLine(Offset(cx, cy), p, Paint()..color = colors.onSurfaceVariant..strokeWidth = 2);
          canvas.drawCircle(p, 7, Paint()..color = colors.secondary);
        }
        canvas.drawCircle(Offset(cx, cy), 12, Paint()..color = colors.primary);
        _label(canvas, 'M', Offset(cx, cy), color: colors.onPrimary, size: 10.5);
        _label(canvas, 'Octahedral Coordination (CN = 6)', Offset(cx, size.height - 14), color: colors.onSurfaceVariant, size: 9.8);
      case 'organometallic':
        // M -- C === O synergic backbonding arrows
        final mPos = Offset(cx - 56, cy);
        final cPos = Offset(cx + 12, cy);
        final oPos = Offset(cx + 68, cy);
        canvas.drawLine(mPos, cPos, Paint()..color = colors.primary..strokeWidth = 3);
        canvas.drawLine(cPos.translate(0, -4), oPos.translate(0, -4), Paint()..color = colors.secondary..strokeWidth = 2.2);
        canvas.drawLine(cPos.translate(0, 0), oPos.translate(0, 0), Paint()..color = colors.secondary..strokeWidth = 2.2);
        canvas.drawLine(cPos.translate(0, 4), oPos.translate(0, 4), Paint()..color = colors.secondary..strokeWidth = 2.2);
        canvas.drawCircle(mPos, 15, Paint()..color = colors.primary);
        canvas.drawCircle(cPos, 12, Paint()..color = colors.surfaceContainerHighest);
        canvas.drawCircle(oPos, 12, Paint()..color = colors.tertiaryContainer);
        _label(canvas, 'M', mPos, color: colors.onPrimary, size: 10.5);
        _label(canvas, 'C', cPos, size: 10.5);
        _label(canvas, 'O', oPos, color: colors.onTertiaryContainer, size: 10.5);
        _label(canvas, 'σ-donation →', Offset(cx - 22, cy - 28), color: colors.secondary, size: 9.6);
        _label(canvas, '← dπ → π* backbonding', Offset(cx - 22, cy + 28), color: colors.primary, size: 9.6);
        _label(canvas, 'Synergic M–CO Bonding (↓ν_CO)', Offset(cx, size.height - 14), color: colors.onSurfaceVariant, size: 9.8);
      case 'cluster_bio':
        // Octahedral deltahedron / cage wireframe
        final pts = [
          Offset(cx, cy - 42),
          Offset(cx - 42, cy - 4),
          Offset(cx + 42, cy - 4),
          Offset(cx, cy + 40),
          Offset(cx - 18, cy + 10),
        ];
        for (var i = 0; i < pts.length; i++) {
          for (var j = i + 1; j < pts.length; j++) {
            canvas.drawLine(pts[i], pts[j], Paint()..color = colors.primary.withValues(alpha: 0.45)..strokeWidth = 1.6);
          }
          canvas.drawCircle(pts[i], 6, Paint()..color = colors.primary);
        }
        _label(canvas, 'closo (n+1) · nido (n+2) · arachno (n+3)', Offset(cx, size.height - 14), color: colors.onSurfaceVariant, size: 9.6);
      default:
        // Clean spectral peaks / periodic / symmetry emblem
        final baseY = size.height - 34;
        canvas.drawLine(Offset(32, baseY), Offset(size.width - 32, baseY), Paint()..color = colors.outline..strokeWidth = 1.5);
        final peaks = [(0.24, 52.0, colors.primary), (0.44, 78.0, colors.secondary), (0.64, 42.0, colors.tertiary), (0.79, 64.0, colors.primary)];
        for (final (fx, h, col) in peaks) {
          final x = size.width * fx;
          canvas.drawLine(Offset(x, baseY), Offset(x, baseY - h), Paint()..color = col..strokeWidth = 4..strokeCap = StrokeCap.round);
        }
        final caption = switch (kind) {
          'acid_base' => 'HSAB · Hard–Hard / Soft–Soft Matching',
          'solid_symmetry' => 'Bravais Lattice · Symmetry · Band Gap',
          'spectra' => 'Electronic Transitions (d–d, LMCT, MLCT)',
          'mechanism' => 'D / I_d / I_a / A · S_N1CB · Marcus ET',
          _ => 'IR · Raman · Multinuclear NMR · EPR · Mössbauer',
        };
        _label(canvas, caption, Offset(cx, size.height - 14), color: colors.onSurfaceVariant, size: 9.6);
    }
  }

  @override
  bool shouldRepaint(covariant _InorganicDiagramPainter old) =>
      old.kind != kind || old.colors != colors;
}
