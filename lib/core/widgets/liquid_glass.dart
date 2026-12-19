import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/appearance.dart';

/// Selective Apple Liquid Glass-inspired container
///
/// Combines a restrained [BackdropFilter] optical blur, a translucent tinted fill,
/// and a subtle specular border highlight. Ideal for floating navigation,
/// transient popovers, search pills, and floating action panels.
class LiquidGlassContainer extends StatelessWidget {
  const LiquidGlassContainer({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = 22.0,
    this.customBorderRadius,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 0.75,
    this.blurSigma = 16.0,
    this.enableBlur = true,
    this.shadows,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final BorderRadius? customBorderRadius;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderWidth;
  final double blurSigma;
  final bool enableBlur;
  final List<BoxShadow>? shadows;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tokens = GlassTokens.of(context);
    final prism = PrismTokens.of(context);
    final light = colors.brightness == Brightness.light;
    final highContrast = MediaQuery.highContrastOf(context);
    final opaque = highContrast || tokens.blur == 0;
    final effectiveBlur = blurSigma.clamp(0.0, tokens.blur).toDouble();
    final effectiveBorderRadius =
        customBorderRadius ?? BorderRadius.circular(borderRadius);
    final effectiveBg = (backgroundColor ?? colors.surfaceContainerLow)
        .withValues(alpha: opaque ? 1 : tokens.opacity);
    final effectiveBorder =
        borderColor ??
        (light
            ? Colors.white.withValues(alpha: highContrast ? .85 : .72)
            : Colors.white.withValues(alpha: highContrast ? .55 : .14));
    final outerHairline = colors.outlineVariant.withValues(
      alpha: highContrast
          ? .78
          : light
          ? .42
          : .26,
    );
    final effectiveShadows =
        shadows ??
        (light
            ? [
                BoxShadow(
                  color: colors.shadow.withValues(alpha: .045),
                  blurRadius: 22,
                  spreadRadius: -2,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: colors.primary.withValues(alpha: tokens.glow * .45),
                  blurRadius: 16,
                  offset: const Offset(0, 2),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .24),
                  blurRadius: 20,
                  spreadRadius: -4,
                  offset: const Offset(0, 8),
                ),
              ]);

    final Gradient? glassGradient = opaque
        ? null
        : prism.enabled
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(
                    prism.colors[0].withValues(alpha: light ? .05 : .045),
                    effectiveBg,
                  ),
                  effectiveBg,
                  Color.alphaBlend(
                    prism.colors[2].withValues(alpha: light ? .035 : .03),
                    effectiveBg,
                  ),
                ],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(
                    Colors.white.withValues(alpha: light ? .42 : .07),
                    effectiveBg,
                  ),
                  effectiveBg,
                  Color.alphaBlend(
                    colors.primary.withValues(alpha: light ? .02 : .03),
                    effectiveBg,
                  ),
                ],
                stops: const [0.0, 0.42, 1.0],
              );

    Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: glassGradient,
        color: opaque ? effectiveBg : null,
        borderRadius: effectiveBorderRadius,
        border: Border.all(
          color: borderColor != null ? effectiveBorder : outerHairline,
          width: borderWidth,
        ),
      ),
      foregroundDecoration: opaque
          ? null
          : BoxDecoration(
              borderRadius: effectiveBorderRadius,
              border: Border.all(
                color: effectiveBorder.withValues(alpha: light ? .55 : .10),
                width: 0.6,
              ),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: light ? .28 : .06),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.28],
              ),
            ),
      child: Material(type: MaterialType.transparency, child: child),
    );

    if (enableBlur && !opaque && effectiveBlur > 0) {
      content = ClipRRect(
        borderRadius: effectiveBorderRadius,
        clipBehavior: clipBehavior,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: effectiveBlur,
            sigmaY: effectiveBlur,
          ),
          child: content,
        ),
      );
    } else {
      content = ClipRRect(
        borderRadius: effectiveBorderRadius,
        clipBehavior: clipBehavior,
        child: content,
      );
    }

    if (effectiveShadows.isNotEmpty) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: effectiveBorderRadius,
          boxShadow: effectiveShadows,
        ),
        child: content,
      );
    }

    if (margin != null) {
      content = Padding(padding: margin!, child: content);
    }

    return content;
  }
}
