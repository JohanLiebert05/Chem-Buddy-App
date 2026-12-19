import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Distinct visual themes for ChemBuddy's four core chemistry workspaces.
enum ChemistrySectionTheme {
  /// Subtle benzene rings, skeletal chains, and organic reaction pathways.
  organic,

  /// Exploratory molecular constellations, particle nodes, and discovery glow.
  curious,

  /// Crystal lattice grids, octahedral coordination complexes, and orbital lobes.
  inorganic,

  /// Sophisticated scientific journal grid, fine margin rules, and minimal diagrams.
  journal,
}

/// Static GPU-cached scientific backdrop with a dedicated [RepaintBoundary] so
/// scrolling, timers, and touch ripples never repaint the background layer.
class OrganicStudyBackground extends StatelessWidget {
  const OrganicStudyBackground({
    super.key,
    required this.child,
    this.theme = ChemistrySectionTheme.organic,
  });

  final Widget child;
  final ChemistrySectionTheme theme;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final contrast = MediaQuery.highContrastOf(context);
    final palette = _paletteFor(theme, colors, dark);

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _ChemistrySectionBackdropPainter(
                  theme: theme,
                  surface: palette.base,
                  tones: palette.glows,
                  lineColor: palette.ink,
                  accentColor: palette.accent,
                  dark: dark,
                  highContrast: contrast,
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }

  static _BackdropPalette _paletteFor(
    ChemistrySectionTheme theme,
    ColorScheme colors,
    bool dark,
  ) {
    switch (theme) {
      case ChemistrySectionTheme.organic:
        return dark
            ? _BackdropPalette(
                base: const Color(0xFF0A0F1A),
                glows: const [
                  Color(0xFF10B981), // subtle emerald carbon accent
                  Color(0xFF4F46E5), // deep academic indigo
                  Color(0xFF0EA5E9), // soft cyan highlight
                ],
                ink: const Color(0xFF6EE7B7),
                accent: const Color(0xFF818CF8),
              )
            : _BackdropPalette(
                base: colors.surface,
                glows: [
                  const Color(0xFF10B981),
                  colors.primary,
                  const Color(0xFF0EA5E9),
                ],
                ink: const Color(0xFF0F766E),
                accent: colors.primary,
              );

      case ChemistrySectionTheme.curious:
        return dark
            ? _BackdropPalette(
                base: const Color(0xFF0D0A1A),
                glows: const [
                  Color(0xFF8B5CF6), // exploratory violet
                  Color(0xFF06B6D4), // discovery cyan
                  Color(0xFFF59E0B), // warm curiosity amber spark
                ],
                ink: const Color(0xFFC4B5FD),
                accent: const Color(0xFF38BDF8),
              )
            : _BackdropPalette(
                base: colors.surface,
                glows: const [
                  Color(0xFF8B5CF6),
                  Color(0xFF06B6D4),
                  Color(0xFFF59E0B),
                ],
                ink: const Color(0xFF6D28D9),
                accent: const Color(0xFF0284C7),
              );

      case ChemistrySectionTheme.inorganic:
        return dark
            ? _BackdropPalette(
                base: const Color(0xFF090E18),
                glows: const [
                  Color(0xFF38BDF8), // crystalline sky blue
                  Color(0xFF64748B), // metallic platinum slate
                  Color(0xFF2DD4BF), // coordination teal
                ],
                ink: const Color(0xFF7DD3FC),
                accent: const Color(0xFF94A3B8),
              )
            : _BackdropPalette(
                base: colors.surface,
                glows: const [
                  Color(0xFF0284C7),
                  Color(0xFF475569),
                  Color(0xFF0D9488),
                ],
                ink: const Color(0xFF0369A1),
                accent: const Color(0xFF475569),
              );

      case ChemistrySectionTheme.journal:
        return dark
            ? _BackdropPalette(
                base: const Color(0xFF0B0D14),
                glows: const [
                  Color(0xFF6366F1), // refined editorial indigo
                  Color(0xFF334155), // charcoal slate depth
                  Color(0xFF0EA5E9), // subtle scientific steel
                ],
                ink: const Color(0xFFCBD5E1),
                accent: const Color(0xFF818CF8),
              )
            : _BackdropPalette(
                base: colors.surface,
                glows: [
                  colors.primary,
                  const Color(0xFF64748B),
                  const Color(0xFF0284C7),
                ],
                ink: const Color(0xFF334155),
                accent: colors.primary,
              );
    }
  }
}

/// Alias for semantic clarity when specifying a chemistry section theme.
typedef ChemistrySectionBackground = OrganicStudyBackground;

class _BackdropPalette {
  const _BackdropPalette({
    required this.base,
    required this.glows,
    required this.ink,
    required this.accent,
  });

  final Color base;
  final List<Color> glows;
  final Color ink;
  final Color accent;
}

class _ChemistrySectionBackdropPainter extends CustomPainter {
  const _ChemistrySectionBackdropPainter({
    required this.theme,
    required this.surface,
    required this.tones,
    required this.lineColor,
    required this.accentColor,
    required this.dark,
    required this.highContrast,
  });

  final ChemistrySectionTheme theme;
  final Color surface;
  final List<Color> tones;
  final Color lineColor;
  final Color accentColor;
  final bool dark;
  final bool highContrast;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final area = Offset.zero & size;
    canvas.drawRect(area, Paint()..color = surface);

    // 1. Subtle layered atmospheric depth (carefully restrained for contrast)
    final glowAlpha = highContrast
        ? 0.03
        : dark
        ? 0.14
        : 0.10;
    final centers = [
      Offset(size.width * 0.08, size.height * 0.10),
      Offset(size.width * 0.94, size.height * 0.36),
      Offset(size.width * 0.16, size.height * 0.88),
    ];
    for (var i = 0; i < tones.length && i < centers.length; i++) {
      final radius = math.max(size.width * 0.85, size.height * 0.48);
      canvas.drawRect(
        area,
        Paint()
          ..shader = RadialGradient(
            colors: [
              tones[i].withValues(alpha: glowAlpha),
              tones[i].withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: centers[i], radius: radius)),
      );
    }

    final strokeAlpha = highContrast
        ? 0.03
        : dark
        ? 0.095
        : 0.075;
    final line = Paint()
      ..color = lineColor.withValues(alpha: strokeAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round;
    final accentLine = Paint()
      ..color = accentColor.withValues(alpha: strokeAlpha * 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.05
      ..strokeCap = StrokeCap.round;
    final dot = Paint()..color = lineColor.withValues(alpha: strokeAlpha * 1.25);

    switch (theme) {
      case ChemistrySectionTheme.organic:
        _paintOrganic(canvas, size, line, accentLine, dot);
        break;
      case ChemistrySectionTheme.curious:
        _paintCurious(canvas, size, line, accentLine, dot);
        break;
      case ChemistrySectionTheme.inorganic:
        _paintInorganic(canvas, size, line, accentLine, dot);
        break;
      case ChemistrySectionTheme.journal:
        _paintJournal(canvas, size, line, accentLine, dot);
        break;
    }
  }

  /// A. Basics of Organic Chemistry: aromatic benzene rings, fused rings,
  /// skeletal alkane chains, and subtle reaction-pathway arrows.
  void _paintOrganic(
    Canvas canvas,
    Size size,
    Paint line,
    Paint accentLine,
    Paint dot,
  ) {
    void drawBenzene(Offset center, double r, {bool aromaticCircle = true}) {
      final pts = <Offset>[];
      final path = Path();
      for (var i = 0; i < 6; i++) {
        final a = (i * math.pi / 3) - math.pi / 6;
        final pt = Offset(
          center.dx + r * math.cos(a),
          center.dy + r * math.sin(a),
        );
        pts.add(pt);
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      path.close();
      canvas.drawPath(path, line);
      if (aromaticCircle) {
        canvas.drawCircle(center, r * 0.56, accentLine);
      } else {
        // Kekule alternating double bonds
        for (final idx in [0, 2, 4]) {
          final a = Offset.lerp(pts[idx], center, 0.2)!;
          final b = Offset.lerp(pts[(idx + 1) % 6], center, 0.2)!;
          canvas.drawLine(a, b, accentLine);
        }
      }
      for (final p in pts) {
        canvas.drawCircle(p, 1.9, dot);
      }
    }

    // Top-right fused aromatic ring + substituent tail
    final topAnchor = Offset(size.width - 34, size.height * 0.14);
    drawBenzene(topAnchor, 36);
    drawBenzene(topAnchor + const Offset(-62, 36), 36, aromaticCircle: false);

    // Mid-left skeletal pathway with subtle reaction arrow
    final leftStart = Offset(14, size.height * 0.48);
    final chain = Path()
      ..moveTo(leftStart.dx, leftStart.dy)
      ..lineTo(leftStart.dx + 22, leftStart.dy - 14)
      ..lineTo(leftStart.dx + 44, leftStart.dy)
      ..lineTo(leftStart.dx + 66, leftStart.dy - 14);
    canvas.drawPath(chain, line);
    // Carbonyl C=O double bond branch
    canvas.drawLine(
      leftStart + const Offset(20, -14),
      leftStart + const Offset(20, -34),
      accentLine,
    );
    canvas.drawLine(
      leftStart + const Offset(24, -14),
      leftStart + const Offset(24, -34),
      accentLine,
    );
    // Subtle reaction arrow
    final arrowY = leftStart.dy + 26;
    canvas.drawLine(
      Offset(leftStart.dx + 6, arrowY),
      Offset(leftStart.dx + 56, arrowY),
      accentLine,
    );
    canvas.drawLine(
      Offset(leftStart.dx + 48, arrowY - 4),
      Offset(leftStart.dx + 56, arrowY),
      accentLine,
    );
    canvas.drawLine(
      Offset(leftStart.dx + 48, arrowY + 4),
      Offset(leftStart.dx + 56, arrowY),
      accentLine,
    );

    // Bottom-right benzene ring
    drawBenzene(Offset(size.width - 28, size.height * 0.84), 42);
  }

  /// B. Curious: exploratory molecular constellations, orbital sparks,
  /// and gentle discovery particle halos.
  void _paintCurious(
    Canvas canvas,
    Size size,
    Paint line,
    Paint accentLine,
    Paint dot,
  ) {
    final nodes = [
      Offset(size.width * 0.86, size.height * 0.11),
      Offset(size.width * 0.72, size.height * 0.19),
      Offset(size.width * 0.92, size.height * 0.26),
      Offset(size.width * 0.08, size.height * 0.40),
      Offset(size.width * 0.18, size.height * 0.52),
      Offset(size.width * 0.06, size.height * 0.64),
      Offset(size.width * 0.84, size.height * 0.78),
      Offset(size.width * 0.94, size.height * 0.90),
    ];

    final edges = [
      (0, 1),
      (1, 2),
      (0, 2),
      (3, 4),
      (4, 5),
      (6, 7),
    ];
    for (final (a, b) in edges) {
      canvas.drawLine(nodes[a], nodes[b], line);
    }
    for (var i = 0; i < nodes.length; i++) {
      final p = nodes[i];
      canvas.drawCircle(p, i.isEven ? 3.2 : 2.2, dot);
      if (i % 3 == 0) {
        canvas.drawCircle(p, 11, accentLine);
        canvas.drawCircle(p, 20, line);
      }
    }

    // Subtle discovery orbital rings in top-right & bottom-left
    canvas.save();
    canvas.translate(size.width * 0.86, size.height * 0.16);
    canvas.rotate(0.45);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 112, height: 42),
      accentLine,
    );
    canvas.rotate(1.15);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 112, height: 42),
      line,
    );
    canvas.restore();
  }

  /// C. Inorganic Chemistry: isometric crystal lattice cubes, octahedral
  /// coordination complex geometry, and subtle atomic orbital lobes.
  void _paintInorganic(
    Canvas canvas,
    Size size,
    Paint line,
    Paint accentLine,
    Paint dot,
  ) {
    // 1. Isometric crystal lattice cube (top-right)
    void drawIsoCube(Offset c, double r) {
      final pts = <Offset>[];
      for (var i = 0; i < 6; i++) {
        final a = (i * math.pi / 3) - math.pi / 2;
        pts.add(Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a)));
      }
      final hex = Path()..moveTo(pts[0].dx, pts[0].dy);
      for (var i = 1; i < 6; i++) {
        hex.lineTo(pts[i].dx, pts[i].dy);
      }
      hex.close();
      canvas.drawPath(hex, line);
      // Inner isometric axes
      for (final idx in [0, 2, 4]) {
        canvas.drawLine(c, pts[idx], accentLine);
      }
      canvas.drawCircle(c, 3.0, dot);
      for (final p in pts) {
        canvas.drawCircle(p, 2.2, dot);
      }
    }

    drawIsoCube(Offset(size.width - 42, size.height * 0.15), 42);
    drawIsoCube(Offset(size.width - 78, size.height * 0.21), 22);

    // 2. Octahedral coordination complex [ML6] (mid-left)
    final oc = Offset(26, size.height * 0.56);
    const rx = 38.0;
    const ry = 16.0;
    const ax = 44.0;
    final top = Offset(oc.dx, oc.dy - ax);
    final bot = Offset(oc.dx, oc.dy + ax);
    final eq = [
      Offset(oc.dx - rx, oc.dy - 4),
      Offset(oc.dx + 14, oc.dy - ry),
      Offset(oc.dx + rx, oc.dy + 4),
      Offset(oc.dx - 14, oc.dy + ry),
    ];
    final plane = Path()..moveTo(eq[0].dx, eq[0].dy);
    for (final p in eq.skip(1)) {
      plane.lineTo(p.dx, p.dy);
    }
    plane.close();
    canvas.drawPath(plane, accentLine);
    for (final p in eq) {
      canvas.drawLine(top, p, line);
      canvas.drawLine(bot, p, line);
      canvas.drawCircle(p, 2.3, dot);
    }
    canvas.drawLine(top, bot, accentLine);
    canvas.drawCircle(top, 2.6, dot);
    canvas.drawCircle(bot, 2.6, dot);
    canvas.drawCircle(oc, 3.6, dot);

    // 3. Subtle d-orbital four-lobe clover (bottom-right)
    final dc = Offset(size.width - 36, size.height * 0.85);
    for (var i = 0; i < 4; i++) {
      canvas.save();
      canvas.translate(dc.dx, dc.dy);
      canvas.rotate(i * math.pi / 2 + math.pi / 4);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, -22), width: 16, height: 34),
        i.isEven ? line : accentLine,
      );
      canvas.restore();
    }
    canvas.drawCircle(dc, 2.6, dot);
  }

  /// D. ChemBuddy Journal: refined scientific-journal micro-grid, editorial
  /// margin rule, and understated molecular line watermark.
  void _paintJournal(
    Canvas canvas,
    Size size,
    Paint line,
    Paint accentLine,
    Paint dot,
  ) {
    final gridPaint = Paint()
      ..color = lineColor.withValues(
        alpha: highContrast
            ? 0.015
            : dark
            ? 0.036
            : 0.032,
      )
      ..strokeWidth = 0.7;

    // Subtle academic graph-paper micro-grid (36px pitch)
    const step = 36.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Editorial vertical margin rule
    final marginX = size.width >= 720 ? 36.0 : 14.0;
    canvas.drawLine(
      Offset(marginX, 0),
      Offset(marginX, size.height),
      accentLine,
    );

    // Minimalist scientific corner diagram (top-right)
    final c = Offset(size.width - 34, 88);
    const r = 28.0;
    final path = Path();
    for (var i = 0; i < 6; i++) {
      final a = (i * math.pi / 3) - math.pi / 6;
      final pt = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
      canvas.drawCircle(pt, 1.8, dot);
    }
    path.close();
    canvas.drawPath(path, line);
    canvas.drawCircle(c, r * 0.54, accentLine);
  }

  @override
  bool shouldRepaint(covariant _ChemistrySectionBackdropPainter old) =>
      theme != old.theme ||
      surface != old.surface ||
      lineColor != old.lineColor ||
      accentColor != old.accentColor ||
      dark != old.dark ||
      highContrast != old.highContrast ||
      !listEquals(tones, old.tones);
}
