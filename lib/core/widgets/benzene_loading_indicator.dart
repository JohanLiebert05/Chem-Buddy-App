import 'dart:math' as math;
import 'package:flutter/material.dart';

import 'claude_loading_text.dart';

/// Interactive & Animated Benzene Bond Formation Loading Indicator.
///
/// Chemically accurate Kekulé & Delocalized resonance representation of Benzene (C₆H₆):
/// - 6 sp² Carbon atom vertices with atomic glow pulses.
/// - Progressive σ-bond (single bond) formation tracing around the hexagon (120° angles).
/// - Dynamic π-bond (double bond) localized formation alternating with aromatic delocalized circle resonance.
/// - Orbiting π-electron cloud particles and glowing resonance energy.
class BenzeneLoadingIndicator extends StatefulWidget {
  final double size;
  final bool showMicrocopy;
  final List<String> thoughts;
  final String? customMessage;
  final Color? primaryColor;
  final Color? accentColor;
  final bool animate;

  const BenzeneLoadingIndicator({
    super.key,
    this.size = 110,
    this.showMicrocopy = true,
    this.thoughts = ClaudeThinkingMicrocopy.askAi,
    this.customMessage,
    this.primaryColor,
    this.accentColor,
    this.animate = true,
  });

  @override
  State<BenzeneLoadingIndicator> createState() =>
      _BenzeneLoadingIndicatorState();
}

class _BenzeneLoadingIndicatorState extends State<BenzeneLoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _masterController;

  @override
  void initState() {
    super.initState();
    _masterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
      value: widget.animate ? 0.0 : 0.88,
    );
  }

  void _syncMotion() {
    final shouldAnimate =
        widget.animate &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (shouldAnimate) {
      if (!_masterController.isAnimating) {
        _masterController.repeat();
      }
    } else {
      _masterController.stop();
      _masterController.value = 0.88;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(covariant BenzeneLoadingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMotion();
  }

  @override
  void dispose() {
    _masterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final primary = widget.primaryColor ?? colors.primary;
    final accent = widget.accentColor ?? colors.tertiary;
    final nodeCore = colors.onSurface;
    final nodeIdle = colors.outlineVariant;

    final benzeneWidget = RepaintBoundary(
      child: AnimatedBuilder(
        animation: _masterController,
        builder: (context, child) {
          final t = _masterController.value;
          final pulse = 0.5 - 0.5 * math.cos(t * 4 * math.pi);
          return CustomPaint(
            size: Size(widget.size, widget.size),
            painter: _BenzeneBondsPainter(
              bondProgress: t,
              resonanceProgress: t,
              pulseProgress: pulse,
              primaryColor: primary,
              accentColor: accent,
              nodeCoreColor: nodeCore,
              nodeIdleColor: nodeIdle,
            ),
          );
        },
      ),
    );

    if (!widget.showMicrocopy && widget.customMessage == null) {
      return benzeneWidget;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        benzeneWidget,
        const SizedBox(height: 14),
        if (widget.customMessage != null)
          Text(
            widget.customMessage!,
            textAlign: TextAlign.center,
            style:  TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              letterSpacing: -0.2,
            ),
          )
        else
          ClaudeThinkingIndicator(
            thoughts: widget.thoughts,
            isCard: false,
            showSparkle: false,
            showThinkingHeader: true,
            thinkingHeader: 'Synthesizing Response',
            fontSize: 13.0,
          ),
      ],
    );
  }
}

/// Custom painter for the dynamic Benzene C₆H₆ formation animation.
class _BenzeneBondsPainter extends CustomPainter {
  final double bondProgress;
  final double resonanceProgress;
  final double pulseProgress;
  final Color primaryColor;
  final Color accentColor;
  final Color nodeCoreColor;
  final Color nodeIdleColor;

  _BenzeneBondsPainter({
    required this.bondProgress,
    required this.resonanceProgress,
    required this.pulseProgress,
    required this.primaryColor,
    required this.accentColor,
    required this.nodeCoreColor,
    required this.nodeIdleColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) * 0.76;
    final innerDoubleOffset = radius * 0.17;

    final vertices = List<Offset>.generate(6, (i) {
      final angle = -math.pi / 2 + (i * math.pi / 3);
      return Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
    });

    // 1. Soft tonal disc (no expensive software MaskFilter.blur per frame)
    final discPaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.06 + (0.04 * pulseProgress));
    canvas.drawCircle(center, radius * 1.05, discPaint);

    // 2. Progressive Sigma (σ) Single Bonds (6 edges)
    final sigmaProgress = (bondProgress / 0.60).clamp(0.0, 1.0);
    const totalEdges = 6;
    final singleBondPaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.88)
      ..strokeWidth = math.max(2.0, size.width * 0.03)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < totalEdges; i++) {
      final edgeStartProgress = i / totalEdges;
      final edgeEndProgress = (i + 1) / totalEdges;

      if (sigmaProgress > edgeStartProgress) {
        final p1 = vertices[i];
        final p2 = vertices[(i + 1) % totalEdges];

        if (sigmaProgress >= edgeEndProgress) {
          canvas.drawLine(p1, p2, singleBondPaint);
        } else {
          final edgeFraction =
              (sigmaProgress - edgeStartProgress) /
              (edgeEndProgress - edgeStartProgress);
          final currentEnd = Offset.lerp(p1, p2, edgeFraction)!;
          canvas.drawLine(p1, currentEnd, singleBondPaint);

          final sparkHalo = Paint()
            ..color = accentColor.withValues(alpha: 0.25);
          canvas.drawCircle(currentEnd, 4.5, sparkHalo);
          final sparkCore = Paint()..color = accentColor;
          canvas.drawCircle(currentEnd, 2.2, sparkCore);
        }
      }
    }

    // 3. Progressive Pi (π) Double Bonds & Aromatic Resonance Ring
    if (bondProgress > 0.40) {
      final piProgress = ((bondProgress - 0.40) / 0.55).clamp(0.0, 1.0);

      final doubleBondPaint = Paint()
        ..color = primaryColor.withValues(alpha: 0.72 * piProgress)
        ..strokeWidth = math.max(1.6, size.width * 0.022)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      const doubleBondIndices = [0, 2, 4];
      for (final i in doubleBondIndices) {
        final p1 = vertices[i];
        final p2 = vertices[(i + 1) % 6];

        final edgeMid = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);
        final toCenter = center - edgeMid;
        final dir = toCenter / toCenter.distance;
        final offsetVec = dir * innerDoubleOffset;

        final insetP1 = Offset.lerp(p1 + offsetVec, p2 + offsetVec, 0.16)!;
        final insetP2 = Offset.lerp(p1 + offsetVec, p2 + offsetVec, 0.84)!;

        final currentInsetEnd = Offset.lerp(insetP1, insetP2, piProgress)!;
        canvas.drawLine(insetP1, currentInsetEnd, doubleBondPaint);
      }

      // 4. Aromatic Delocalized π-Electron Ring
      final innerCircleRadius = radius * 0.50;
      final resonancePaint = Paint()
        ..color = primaryColor.withValues(
          alpha: 0.25 * piProgress + (0.15 * pulseProgress),
        )
        ..strokeWidth = math.max(1.4, size.width * 0.018)
        ..style = PaintingStyle.stroke;

      canvas.drawCircle(center, innerCircleRadius, resonancePaint);

      const electronCount = 3;
      final electronHalo = Paint()..color = accentColor.withValues(alpha: 0.22);
      final electronPaint = Paint()..color = accentColor;
      for (int e = 0; e < electronCount; e++) {
        final eAngle =
            (resonanceProgress * 2 * math.pi) +
            (e * 2 * math.pi / electronCount);
        final ePos = Offset(
          center.dx + innerCircleRadius * math.cos(eAngle),
          center.dy + innerCircleRadius * math.sin(eAngle),
        );
        canvas.drawCircle(ePos, 3.8, electronHalo);
        canvas.drawCircle(ePos, 1.9, electronPaint);
      }
    }

    // 5. Carbon Atom Vertices (sp² Hybridized Nodes)
    for (int i = 0; i < 6; i++) {
      final vertexProgress = i / 6.0;
      final isActivated = sigmaProgress >= vertexProgress;
      final nodeCenter = vertices[i];

      if (isActivated) {
        final nodeHalo = Paint()
          ..color = primaryColor.withValues(alpha: 0.22 + (0.14 * pulseProgress));
        canvas.drawCircle(
          nodeCenter,
          math.max(4.0, size.width * 0.055),
          nodeHalo,
        );
      }

      final nodePaint = Paint()
        ..color = isActivated ? nodeCoreColor : nodeIdleColor;
      canvas.drawCircle(
        nodeCenter,
        math.max(2.2, size.width * 0.032),
        nodePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BenzeneBondsPainter oldDelegate) =>
      oldDelegate.bondProgress != bondProgress ||
      oldDelegate.resonanceProgress != resonanceProgress ||
      oldDelegate.pulseProgress != pulseProgress ||
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.nodeCoreColor != nodeCoreColor;
}

/// Compact Benzene Loading Bubble for chat streams & in-line actions.
class BenzeneThinkingBubble extends StatelessWidget {
  final List<String> thoughts;
  final VoidCallback? onCancel;

  const BenzeneThinkingBubble({
    super.key,
    this.thoughts = ClaudeThinkingMicrocopy.askAi,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14, left: 4, right: 32),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomRight: Radius.circular(20),
            bottomLeft: Radius.circular(6),
          ),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.45),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const BenzeneLoadingIndicator(size: 34, showMicrocopy: false),
            const SizedBox(width: 12),
            Flexible(
              child: ClaudeThinkingIndicator(
                thoughts: thoughts,
                isCard: false,
                showSparkle: false,
                showThinkingHeader: true,
                thinkingHeader: 'Synthesizing',
                fontSize: 13.0,
                onCancel: onCancel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
