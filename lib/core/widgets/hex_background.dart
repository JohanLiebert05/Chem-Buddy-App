import 'package:flutter/material.dart';

import '../theme/appearance.dart';

/// Calm Material 3 Expressive atmospheric canvas without busy grid overdraw.
class HexBackground extends StatelessWidget {
  const HexBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.findAncestorWidgetOfExactType<HexBackground>() != null) {
      return child;
    }
    final colors = Theme.of(context).colorScheme;
    final glass = GlassTokens.of(context);
    final prism = PrismTokens.of(context);
    final isLight = colors.brightness == Brightness.light;
    final topWash = prism.enabled
        ? Color.alphaBlend(
            prism.colors.first.withValues(alpha: isLight ? .05 : .07),
            colors.surface,
          )
        : Color.alphaBlend(
            colors.primary.withValues(
              alpha: (glass.glow * (isLight ? .55 : .75)).clamp(0.0, 0.08),
            ),
            colors.surface,
          );

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.42, 1.0],
          colors: [topWash, colors.surface, colors.surface],
        ),
      ),
      child: child,
    );
  }
}
