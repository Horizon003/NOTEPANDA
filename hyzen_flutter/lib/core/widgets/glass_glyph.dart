import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'panda_icon.dart';

/// Lightweight vector badge for glass-inspired surfaces. No per-item backdrop
/// filters, raster atlas or platform-specific glass API. The host control owns
/// its accessible label and minimum touch target.
class HGlassGlyph extends StatelessWidget {
  const HGlassGlyph({super.key, this.mark, this.icon, required this.color,
    this.size = 40, this.plain = false}) : assert((mark == null) != (icon == null));

  final PandaMark? mark;
  final IconData? icon;
  final Color color;
  final double size;
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final scheme = theme.colorScheme;
    final tint = adaptiveAccent(context, color);
    // Blend toward the foreground so even light category colors remain legible.
    final ink = highContrast ? scheme.onSurface : plain ? tint : Color.alphaBlend(
      scheme.onSurface.withValues(alpha: dark ? .25 : .52), tint);
    final glyphSize = plain ? size : size * .54;
    final glyph = mark != null
      ? PandaIcon(mark!, size: glyphSize, color: ink)
      : Icon(icon, size: glyphSize, color: ink);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: plain ? Center(child: glyph) : DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * .29),
            color: highContrast ? scheme.surface : null,
            gradient: highContrast ? null : LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(tint.withValues(alpha: dark ? .26 : .10), scheme.surface),
                Color.alphaBlend(tint.withValues(alpha: dark ? .14 : .27), scheme.surface),
              ],
            ),
            border: Border.all(color: highContrast ? scheme.onSurface :
              Color.alphaBlend(tint.withValues(alpha: .25), scheme.outlineVariant)),
            boxShadow: highContrast ? null : [
              BoxShadow(color: scheme.shadow.withValues(alpha: dark ? .16 : .07),
                blurRadius: size * .18, offset: Offset(0, size * .055)),
            ],
          ),
          child: Center(child: glyph),
        ),
      ),
    );
  }
}

/// Stable child identity; size and opacity interpolate in both directions.
/// Never animate the editable TextField itself or re-parent navigator keys.
class HReveal extends StatelessWidget {
  const HReveal({super.key, required this.visible, required this.child});
  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedCrossFade(
    firstChild: const SizedBox(width: double.infinity, height: 0),
    secondChild: child,
    crossFadeState: visible ? CrossFadeState.showSecond : CrossFadeState.showFirst,
    duration: HMotion.duration(context, HMotion.medium),
    reverseDuration: HMotion.duration(context, HMotion.fast),
    firstCurve: Curves.easeOut,
    secondCurve: Curves.easeOut,
    sizeCurve: HMotion.curve,
    alignment: Alignment.topCenter,
  );
}
