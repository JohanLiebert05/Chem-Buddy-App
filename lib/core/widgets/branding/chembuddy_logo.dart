import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Official ChemBuddy 3D Isometric Crystal Lattice Logo.
///
/// Faithfully renders the ChemBuddy geometric mark at infinite vector crispness:
/// - Outer 2x2x2 isometric cubic-hexagonal slate lattice with cobalt/slate nodes
/// - Inner concentric electric-indigo cube wireframe with true back/front depth
/// - Suspended central faceted cyan octahedron crystal with real-time 3D rotation
///   and directional facet shading
class ChemBuddyLogo extends StatefulWidget {
  const ChemBuddyLogo({
    super.key,
    this.size = 56,
    this.animated = true,
    this.showBadge = true,
    this.playLaunchIntro = false,
  });

  final double size;
  final bool animated;
  final bool showBadge;

  /// When true (e.g. on the app launch screen), plays a staged 1.15s crystal
  /// lattice assembly & octahedron reveal before transitioning into calm
  /// ambient rotation.
  final bool playLaunchIntro;

  @override
  State<ChemBuddyLogo> createState() => _ChemBuddyLogoState();
}

class _ChemBuddyLogoState extends State<ChemBuddyLogo>
    with TickerProviderStateMixin {
  late final AnimationController _ambientController;
  late final AnimationController _introController;

  @override
  void initState() {
    super.initState();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 10500),
    );
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1950),
      value: widget.playLaunchIntro ? 0.0 : 1.0,
    );
  }

  void _syncMotion() {
    final animate =
        widget.animated &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (animate) {
      if (widget.playLaunchIntro &&
          _introController.status == AnimationStatus.dismissed) {
        _introController.forward();
      } else if (!widget.playLaunchIntro) {
        _introController.value = 1.0;
      }
      if (!_ambientController.isAnimating) {
        _ambientController.repeat();
      }
    } else {
      _ambientController.stop();
      _ambientController.value = 0.0;
      _introController.stop();
      _introController.value = 1.0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(covariant ChemBuddyLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playLaunchIntro && !oldWidget.playLaunchIntro) {
      _introController.value = 0.0;
    }
    _syncMotion();
  }

  @override
  void dispose() {
    _ambientController.dispose();
    _introController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final reduced = MediaQuery.disableAnimationsOf(context);

    final painterWidget = RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_ambientController, _introController]),
        builder: (context, _) {
          final intro = reduced ? 1.0 : _introController.value;
          final ambient = reduced ? 0.0 : _ambientController.value;
          return CustomPaint(
            size: Size.square(widget.size),
            painter: _ChemBuddyCrystalPainter(
              introProgress: intro,
              ambientPhase: ambient,
              isDark: isDark,
            ),
          );
        },
      ),
    );

    if (!widget.showBadge) {
      return SizedBox.square(dimension: widget.size, child: painterWidget);
    }

    return Container(
      width: widget.size,
      height: widget.size,
      padding: EdgeInsets.all(widget.size * 0.09),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.size * 0.28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  const Color(0xFF1A2036).withValues(alpha: 0.92),
                  const Color(0xFF101525).withValues(alpha: 0.96),
                ]
              : [
                  Colors.white.withValues(alpha: 0.94),
                  const Color(0xFFF1F5FF).withValues(alpha: 0.92),
                ],
        ),
        border: Border.all(
          color: isDark
              ? const Color(0xFF6366F1).withValues(alpha: 0.30)
              : const Color(0xFF4F46E5).withValues(alpha: 0.16),
          width: math.max(0.8, widget.size * 0.02),
        ),
        boxShadow: [
          BoxShadow(
            color: (isDark ? const Color(0xFF4F46E5) : const Color(0xFF312E81))
                .withValues(alpha: isDark ? 0.22 : 0.10),
            blurRadius: widget.size * 0.32,
            offset: Offset(0, widget.size * 0.08),
          ),
        ],
      ),
      child: painterWidget,
    );
  }
}

/// Official ChemBuddy typographic wordmark ("Chem" bold + "Buddy" electric indigo).
class ChemBuddyWordmark extends StatelessWidget {
  const ChemBuddyWordmark({super.key, this.fontSize = 28});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'Chem',
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.9,
              color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0D152B),
            ),
          ),
          TextSpan(
            text: 'Buddy',
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.7,
              color: isDark ? const Color(0xFF818CF8) : const Color(0xFF5046E5),
            ),
          ),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}

class _Vec3 {
  const _Vec3(this.x, this.y, this.z);
  final double x;
  final double y;
  final double z;

  _Vec3 rotateY(double rad) {
    final c = math.cos(rad);
    final s = math.sin(rad);
    return _Vec3(x * c + z * s, y, -x * s + z * c);
  }

  _Vec3 operator +(_Vec3 o) => _Vec3(x + o.x, y + o.y, z + o.z);
  _Vec3 operator -(_Vec3 o) => _Vec3(x - o.x, y - o.y, z - o.z);
  _Vec3 operator *(double s) => _Vec3(x * s, y * s, z * s);

  _Vec3 cross(_Vec3 o) =>
      _Vec3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);

  double dot(_Vec3 o) => x * o.x + y * o.y + z * o.z;

  _Vec3 normalized() {
    final len = math.sqrt(x * x + y * y + z * z);
    if (len < 1e-6) return const _Vec3(0, 1, 0);
    return _Vec3(x / len, y / len, z / len);
  }
}

class _Face {
  const _Face(this.a, this.b, this.c, this.depth, this.light);
  final Offset a;
  final Offset b;
  final Offset c;
  final double depth;
  final double light;
}

class _ChemBuddyCrystalPainter extends CustomPainter {
  const _ChemBuddyCrystalPainter({
    required this.introProgress,
    required this.ambientPhase,
    required this.isDark,
  });

  final double introProgress;
  final double ambientPhase;
  final bool isDark;

  static const double _cos30 = 0.86602540378;
  static const double _sin30 = 0.5;

  Offset _project(_Vec3 p, Offset center, double scale) {
    // Standard isometric projection: +x down-right, +z down-left, +y up
    final dx = (p.x - p.z) * _cos30 * scale;
    final dy = ((p.x + p.z) * _sin30 - p.y) * scale;
    return Offset(center.dx + dx, center.dy + dy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseScale = size.shortestSide * 0.245;

    final outerEase = Curves.easeOutCubic.transform(
      (introProgress / 0.55).clamp(0.0, 1.0),
    );
    final innerEase = Curves.easeOutCubic.transform(
      ((introProgress - 0.16) / 0.50).clamp(0.0, 1.0),
    );
    final crystalEase = Curves.easeOutBack.transform(
      ((introProgress - 0.28) / 0.56).clamp(0.0, 1.0),
    );

    final breathe = 1.0 + 0.018 * math.sin(ambientPhase * 2 * math.pi);
    final scale = baseScale * breathe;

    final slateOuter = isDark
        ? const Color(0xFF7B90B2)
        : const Color(0xFF607089);
    final slateBack = isDark
        ? const Color(0xFF475569).withValues(alpha: 0.48)
        : const Color(0xFF94A3B8).withValues(alpha: 0.52);
    final indigoMain = isDark
        ? const Color(0xFF7C74FF)
        : const Color(0xFF5345E8);
    final indigoBack = isDark
        ? const Color(0xFF6366F1).withValues(alpha: 0.36)
        : const Color(0xFF818CF8).withValues(alpha: 0.45);
    final cobaltNode = isDark
        ? const Color(0xFF6C63FF)
        : const Color(0xFF4D41E1);
    final slateNode = isDark
        ? const Color(0xFF7B90B2)
        : const Color(0xFF64748B);

    final outerStroke = math.max(1.1, size.shortestSide * 0.022);
    final innerStroke = math.max(1.3, size.shortestSide * 0.026);

    // 1. Subtle ambient cyan halo behind the central crystal
    if (crystalEase > 0.01) {
      final haloRadius = scale * 1.18 * crystalEase;
      final haloPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(
              0xFF22D3EE,
            ).withValues(alpha: (isDark ? 0.22 : 0.15) * crystalEase),
            const Color(
              0xFF6366F1,
            ).withValues(alpha: (isDark ? 0.08 : 0.05) * crystalEase),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: haloRadius));
      canvas.drawCircle(center, haloRadius, haloPaint);
    }

    // 2. Outer 2x2x2 cube lattice — back struts first, then front struts
    if (outerEase > 0.001) {
      _drawOuterLattice(
        canvas: canvas,
        center: center,
        scale: scale,
        progress: outerEase,
        backColor: slateBack,
        frontColor: slateOuter,
        strokeWidth: outerStroke,
      );
    }

    // 3. Inner concentric indigo cube — back edges (behind the cyan crystal)
    const innerR = 0.52;
    if (innerEase > 0.001) {
      _drawInnerCubeHalf(
        canvas: canvas,
        center: center,
        scale: scale,
        r: innerR,
        progress: innerEase,
        frontHalf: false,
        color: indigoBack,
        strokeWidth: innerStroke * 0.85,
      );
    }

    // 4. Central 3D rotating faceted cyan diamond octahedron
    if (crystalEase > 0.01) {
      final spinAngle =
          (math.pi / 4) +
          (ambientPhase * 2 * math.pi) +
          ((1.0 - introProgress) * math.pi * 0.65);
      _drawCyanOctahedron(
        canvas: canvas,
        center: center,
        scale: scale * 0.56 * crystalEase.clamp(0.0, 1.06),
        angleY: spinAngle,
        isDark: isDark,
      );
    }

    // 5. Inner concentric indigo cube — front edges (framing the cyan crystal)
    if (innerEase > 0.001) {
      _drawInnerCubeHalf(
        canvas: canvas,
        center: center,
        scale: scale,
        r: innerR,
        progress: innerEase,
        frontHalf: true,
        color: indigoMain,
        strokeWidth: innerStroke,
      );
    }

    // 6. Outer lattice nodes (6 cobalt corners + 6 slate midpoints)
    if (outerEase > 0.15) {
      final nodeScale = ((outerEase - 0.15) / 0.85).clamp(0.0, 1.0);
      final bigR = math.max(2.0, size.shortestSide * 0.044) * nodeScale;
      final midR = math.max(1.5, size.shortestSide * 0.032) * nodeScale;

      // Exact 6 outer hexagon corners of the [-1,1]^3 isometric cube
      const hexCorners = [
        _Vec3(-1, 1, -1), // top
        _Vec3(1, 1, -1), // top-right
        _Vec3(1, -1, -1), // bottom-right
        _Vec3(1, -1, 1), // bottom
        _Vec3(-1, -1, 1), // bottom-left
        _Vec3(-1, 1, 1), // top-left
      ];
      const hexMidpoints = [
        _Vec3(0, 1, -1), // top-right edge mid
        _Vec3(1, 0, -1), // right edge mid
        _Vec3(1, -1, 0), // bottom-right edge mid
        _Vec3(0, -1, 1), // bottom-left edge mid
        _Vec3(-1, 0, 1), // left edge mid
        _Vec3(-1, 1, 0), // top-left edge mid
      ];

      final midPaint = Paint()..color = slateNode;
      for (final p in hexMidpoints) {
        canvas.drawCircle(_project(p, center, scale), midR, midPaint);
      }

      final cornerPaint = Paint()..color = cobaltNode;
      for (final p in hexCorners) {
        final pt = _project(p, center, scale);
        canvas.drawCircle(pt, bigR, cornerPaint);
      }
    }

    // 7. Inner cube vertex nodes (7 visible indigo spheres, including center front)
    if (innerEase > 0.25) {
      final nodeScale = ((innerEase - 0.25) / 0.75).clamp(0.0, 1.0);
      final innerNodeR = math.max(1.8, size.shortestSide * 0.039) * nodeScale;
      const innerNodes = [
        _Vec3(-innerR, innerR, -innerR), // top
        _Vec3(innerR, innerR, -innerR), // top-right
        _Vec3(innerR, -innerR, -innerR), // bottom-right
        _Vec3(innerR, -innerR, innerR), // bottom
        _Vec3(-innerR, -innerR, innerR), // bottom-left
        _Vec3(-innerR, innerR, innerR), // top-left
        _Vec3(innerR, innerR, innerR), // front-center
      ];
      final nodePaint = Paint()..color = indigoMain;
      for (final p in innerNodes) {
        canvas.drawCircle(_project(p, center, scale), innerNodeR, nodePaint);
      }
    }
  }

  void _drawOuterLattice({
    required Canvas canvas,
    required Offset center,
    required double scale,
    required double progress,
    required Color backColor,
    required Color frontColor,
    required double strokeWidth,
  }) {
    final backPaint = Paint()
      ..color = backColor
      ..strokeWidth = strokeWidth * 0.85
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final frontPaint = Paint()
      ..color = frontColor
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Back-face diagonal cross struts for subtle 3D crystal depth
    const backEdges = [
      (_Vec3(-1, 0, 1), _Vec3(0, 1, -1)),
      (_Vec3(1, 0, -1), _Vec3(0, 1, -1)),
      (_Vec3(-1, 0, 1), _Vec3(0, -1, 1)),
      (_Vec3(1, 0, -1), _Vec3(0, -1, 1)),
    ];
    for (final (a, b) in backEdges) {
      final pa = _project(a, center, scale);
      final pb = _project(b, center, scale);
      canvas.drawLine(
        Offset.lerp(center, pa, progress)!,
        Offset.lerp(center, pb, progress)!,
        backPaint,
      );
    }

    // Outer hexagonal perimeter + isometric 2x2x2 cube face grid lines
    const frontEdges = [
      // Outer hexagon rim
      (_Vec3(-1, 1, -1), _Vec3(1, 1, -1)),
      (_Vec3(1, 1, -1), _Vec3(1, -1, -1)),
      (_Vec3(1, -1, -1), _Vec3(1, -1, 1)),
      (_Vec3(1, -1, 1), _Vec3(-1, -1, 1)),
      (_Vec3(-1, -1, 1), _Vec3(-1, 1, 1)),
      (_Vec3(-1, 1, 1), _Vec3(-1, 1, -1)),
      // 3 main Y-axis / isometric spokes from outer corners to center
      (_Vec3(-1, 1, -1), _Vec3(1, -1, 1)),
      (_Vec3(1, 1, -1), _Vec3(-1, -1, 1)),
      (_Vec3(-1, 1, 1), _Vec3(1, -1, -1)),
      // Midpoint 2x2x2 lattice grid lines on the 3 visible faces
      (_Vec3(0, 1, -1), _Vec3(0, -1, 1)),
      (_Vec3(-1, 1, 0), _Vec3(1, -1, 0)),
      (_Vec3(-1, 0, 1), _Vec3(1, 0, -1)),
    ];

    for (final (a, b) in frontEdges) {
      final pa = _project(a, center, scale);
      final pb = _project(b, center, scale);
      canvas.drawLine(
        Offset.lerp(center, pa, progress)!,
        Offset.lerp(center, pb, progress)!,
        frontPaint,
      );
    }
  }

  void _drawInnerCubeHalf({
    required Canvas canvas,
    required Offset center,
    required double scale,
    required double r,
    required double progress,
    required bool frontHalf,
    required Color color,
    required double strokeWidth,
  }) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // In our isometric projection (+x down-right, +z down-left, +y up):
    // Front-most vertex is (r, r, r)? Wait: depth along viewer ray (1, 1, 1) ->
    // Wait: screen y = (x + z)*0.5 - y. The viewer looks from (+1, +1, +1) toward (-1, -1, -1)!
    // So the back-most vertex is (-r, -r, -r) and the front-most vertex is (+r, +r, +r).
    final edges = frontHalf
        ? [
            // Inner cube outer hexagon silhouette
            (_Vec3(-r, r, -r), _Vec3(r, r, -r)),
            (_Vec3(r, r, -r), _Vec3(r, -r, -r)),
            (_Vec3(r, -r, -r), _Vec3(r, -r, r)),
            (_Vec3(r, -r, r), _Vec3(-r, -r, r)),
            (_Vec3(-r, -r, r), _Vec3(-r, r, r)),
            (_Vec3(-r, r, r), _Vec3(-r, r, -r)),
            // Front-center Y-trident meeting at (r, r, r)
            (_Vec3(r, r, r), _Vec3(r, r, -r)),
            (_Vec3(r, r, r), _Vec3(-r, r, r)),
            (_Vec3(r, r, r), _Vec3(r, -r, r)),
          ]
        : [
            // Back-center Y-trident meeting at (-r, -r, -r)
            (_Vec3(-r, -r, -r), _Vec3(-r, r, -r)),
            (_Vec3(-r, -r, -r), _Vec3(r, -r, -r)),
            (_Vec3(-r, -r, -r), _Vec3(-r, -r, r)),
          ];

    for (final (a, b) in edges) {
      final pa = _project(a, center, scale);
      final pb = _project(b, center, scale);
      canvas.drawLine(
        Offset.lerp(center, pa, progress)!,
        Offset.lerp(center, pb, progress)!,
        paint,
      );
    }
  }

  void _drawCyanOctahedron({
    required Canvas canvas,
    required Offset center,
    required double scale,
    required double angleY,
    required bool isDark,
  }) {
    final top = const _Vec3(0, 1.32, 0);
    final bottom = const _Vec3(0, -1.32, 0);
    final eq = [
      const _Vec3(1.0, 0, 0).rotateY(angleY),
      const _Vec3(0, 0, 1.0).rotateY(angleY),
      const _Vec3(-1.0, 0, 0).rotateY(angleY),
      const _Vec3(0, 0, -1.0).rotateY(angleY),
    ];

    final lightDir = const _Vec3(-0.45, 0.75, 0.48).normalized();
    final viewDir = const _Vec3(1, 1, 1).normalized();
    final faces = <_Face>[];

    void addTri(_Vec3 v0, _Vec3 v1, _Vec3 v2) {
      final centroid = (v0 + v1 + v2) * (1 / 3);
      var normal = (v1 - v0).cross(v2 - v0).normalized();
      // Ensure outward-facing normal
      if (normal.dot(centroid) < 0) {
        normal = normal * -1;
      }
      // Cull back-facing facets
      if (normal.dot(viewDir) <= -0.05) return;
      final light = (normal.dot(lightDir) * 0.5 + 0.5).clamp(0.0, 1.0);
      final depth = centroid.dot(viewDir);
      faces.add(
        _Face(
          _project(v0, center, scale),
          _project(v1, center, scale),
          _project(v2, center, scale),
          depth,
          light,
        ),
      );
    }

    for (var i = 0; i < 4; i++) {
      final a = eq[i];
      final b = eq[(i + 1) % 4];
      addTri(top, a, b);
      addTri(bottom, b, a);
    }

    faces.sort((a, b) => a.depth.compareTo(b.depth));

    final edgePaint = Paint()
      ..color = isDark
          ? const Color(0xFF67E8F9).withValues(alpha: 0.72)
          : const Color(0xFF06B6D4).withValues(alpha: 0.75)
      ..strokeWidth = math.max(0.8, scale * 0.04)
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (final f in faces) {
      final path = Path()
        ..moveTo(f.a.dx, f.a.dy)
        ..lineTo(f.b.dx, f.b.dy)
        ..lineTo(f.c.dx, f.c.dy)
        ..close();

      final color = Color.lerp(
        const Color(0xFF0891B2),
        const Color(0xFF99F6FF),
        f.light,
      )!;
      final fillPaint = Paint()
        ..color = color.withValues(alpha: 0.92)
        ..style = PaintingStyle.fill;
      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, edgePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ChemBuddyCrystalPainter oldDelegate) {
    return oldDelegate.introProgress != introProgress ||
        oldDelegate.ambientPhase != ambientPhase ||
        oldDelegate.isDark != isDark;
  }
}
