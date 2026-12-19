import 'package:flutter/material.dart';

import 'expressive_motion.dart';

/// Staggered fade + gentle iOS-style rise for dashboard sections.
/// Drops Opacity and Transform layers completely once settled for zero idle GPU cost.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delay = (index * 18).clamp(0, 90);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + delay),
      curve: kExpressiveCurve,
      builder: (context, value, child) {
        if (value >= 0.999) {
          return child!;
        }
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// Lazy viewport-built dashboard list so offscreen cards do not stall frame 1.
class AnimatedDashboardList extends StatelessWidget {
  const AnimatedDashboardList({
    super.key,
    required this.children,
    this.padding,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: padding,
      itemCount: children.length,
      itemBuilder: (context, i) => FadeSlideIn(index: i, child: children[i]),
    );
  }
}
