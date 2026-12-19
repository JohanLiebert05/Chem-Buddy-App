import 'expressive_motion.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../theme/app_colors.dart';
import '../utils/haptics.dart';

/// 3D Perspective Flip Card Widget for Active Recall Flashcards.
/// Animates 180 degrees along the Y-axis with realistic depth perspective.
class FlipCard3D extends StatefulWidget {
  const FlipCard3D({
    super.key,
    required this.front,
    required this.back,
    this.isFlipped = false,
    this.onFlip,
    this.duration = const Duration(milliseconds: 360),
    this.canTapToFlip = true,
  });

  final Widget front;
  final Widget back;
  final bool isFlipped;
  final ValueChanged<bool>? onFlip;
  final Duration duration;
  final bool canTapToFlip;

  @override
  State<FlipCard3D> createState() => FlipCard3DState();
}

class FlipCard3DState extends State<FlipCard3D>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController.unbounded(
    vsync: this,
    value: widget.isFlipped ? 1.0 : 0.0,
  );
  double _target = 0.0;

  @override
  void initState() {
    super.initState();
    _target = widget.isFlipped ? 1.0 : 0.0;
  }

  @override
  void didUpdateWidget(FlipCard3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isFlipped != oldWidget.isFlipped) {
      if (widget.isFlipped) {
        _flipToBack();
      } else {
        _flipToFront();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void flip() {
    AppHaptics.selection();
    if (_target < 0.5) {
      _flipToBack();
      widget.onFlip?.call(true);
    } else {
      _flipToFront();
      widget.onFlip?.call(false);
    }
  }

  void _animateTo(double target) {
    _target = target;
    if (mounted && MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = target;
      return;
    }
    _controller.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 280, damping: 28),
        _controller.value,
        target,
        _controller.velocity,
      ),
    );
  }

  void _flipToBack() => _animateTo(1.0);

  void _flipToFront() => _animateTo(0.0);

  @override
  Widget build(BuildContext context) {
    return SpringPress(
      child: GestureDetector(
        onTap: widget.canTapToFlip ? flip : null,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final progress = _controller.value.clamp(-0.08, 1.08);
            final angle = progress * math.pi;
            final isShowingFront = progress <= 0.5;

            final transform = Matrix4.identity()
              ..setEntry(3, 2, 0.0011)
              ..rotateY(angle);

            if (!isShowingFront) {
              transform.rotateY(math.pi);
            }

            return Transform(
              transform: transform,
              alignment: Alignment.center,
              child: isShowingFront
                  ? _buildCardSide(widget.front, isFront: true)
                  : _buildCardSide(widget.back, isFront: false),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCardSide(Widget content, {required bool isFront}) {
    final colors = Theme.of(context).colorScheme;
    final isLight = colors.brightness == Brightness.light;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLight ? 0.06 : 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          content,
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.flip_camera_android_rounded,
                    size: 12,
                    color: isFront
                        ? colors.onSurfaceVariant
                        : AppColors.adaptive(context, AppColors.statusSuccess),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isFront ? 'Flip' : 'Answer',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: isFront
                          ? colors.onSurfaceVariant
                          : AppColors.adaptive(
                              context,
                              AppColors.statusSuccess,
                            ),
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
