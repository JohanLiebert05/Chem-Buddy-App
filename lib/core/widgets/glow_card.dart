import 'expressive_motion.dart';

import 'package:flutter/material.dart';

import 'liquid_glass.dart';
import '../utils/haptics.dart';

/// Material 3 Expressive Container Card
///
/// Clean tonal surface, gentle rounded corners, responsive ink response,
/// with no jarring neon blur or unnecessary shadow bloat.
class GlowCard extends StatefulWidget {
  const GlowCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.borderColor,
    this.borderRadius = 22.0,
    this.backgroundColor,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? borderColor;
  final double borderRadius;
  final Color? backgroundColor;

  @override
  State<GlowCard> createState() => _GlowCardState();
}

class _GlowCardState extends State<GlowCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final interactive = widget.onTap != null;
    final hoverBorder = _hovered && interactive
        ? (widget.borderColor ?? colors.primary.withValues(alpha: 0.36))
        : widget.borderColor;

    final cardContent = LiquidGlassContainer(
      enableBlur: false,
      borderRadius: widget.borderRadius,
      backgroundColor: widget.backgroundColor,
      borderColor: hoverBorder,
      child: Material(
        color: Colors.transparent,
        child: SpringPress(
          child: InkWell(
            onTap: widget.onTap == null
                ? null
                : () {
                    AppHaptics.selection();
                    widget.onTap!();
                  },
            onHover: interactive
                ? (v) {
                    if (v != _hovered) setState(() => _hovered = v);
                  }
                : null,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            child: Padding(
              padding: widget.padding,
              child: SizedBox(width: double.infinity, child: widget.child),
            ),
          ),
        ),
      ),
    );

    return cardContent;
  }
}

/// Material 3 Expressive Primary Action Button
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: SpringPress(
        child: FilledButton(
          onPressed: loading || onPressed == null
              ? null
              : () {
                  AppHaptics.confirm();
                  onPressed!();
                },
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Theme.of(context).colorScheme.onPrimary,
            disabledBackgroundColor: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            elevation: 0,
          ),
          child: loading
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 18),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Cohesive Material 3 Expressive Section Header without emoji clutter
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action, this.icon});

  final String text;
  final Widget? action;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final cleanText = _stripDecorativeEmojis(text);
    final colors = Theme.of(context).colorScheme;

    final titleWidget = Text(
      cleanText,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: colors.onSurface,
      ),
    );

    if (icon == null && action == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 22),
        child: titleWidget,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 22),
      child: Row(
        mainAxisSize: action != null ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (action != null) Expanded(child: titleWidget) else titleWidget,
          ?action,
        ],
      ),
    );
  }

  static String _stripDecorativeEmojis(String s) {
    return s
        .replaceAll(
          RegExp(
            r'[\u{1F300}-\u{1F9FF}\u{2600}-\u{26FF}\u{2700}-\u{27BF}]',
            unicode: true,
          ),
          '',
        )
        .trim();
  }
}
