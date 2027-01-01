import 'package:flutter/material.dart';
import 'tokens.dart';

/// Lumen's horizontal tint control, keeping Flutter's native drag,
/// focus, discrete divisions and semantic actions.
SliderThemeData lumenSlider(ColorScheme scheme) => SliderThemeData(
  trackHeight: 7,
  trackGap: 0,
  trackShape: const _Track(),
  thumbShape: const LumenThumb(),
  overlayShape: const RoundSliderOverlayShape(overlayRadius: 24),
  overlayColor: HColors.notebookYellow.withValues(alpha: .18),
  activeTrackColor: HColors.notebookYellow,
  inactiveTrackColor: scheme.brightness == Brightness.light
      ? HColors.outlineStrong
      : scheme.outline,
  tickMarkShape: SliderTickMarkShape.noTickMark,
  thumbColor: const Color(0xE6FFFFFF),
  disabledThumbColor: scheme.surfaceContainerHighest,
  minThumbSeparation: 0,
);

class _Track extends RoundedRectSliderTrackShape {
  const _Track();
  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
    double additionalActiveTrackHeight = 0,
  }) => super.paint(
    context,
    offset,
    parentBox: parentBox,
    sliderTheme: sliderTheme,
    enableAnimation: enableAnimation,
    textDirection: textDirection,
    thumbCenter: thumbCenter,
    secondaryOffset: secondaryOffset,
    isEnabled: isEnabled,
    isDiscrete: isDiscrete,
    additionalActiveTrackHeight: 0,
  );
}

class LumenThumb extends SliderComponentShape {
  const LumenThumb();
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(44, 32);
  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 44, height: 32),
      const Radius.circular(19),
    );
    final enabled = enableAnimation.value;
    final glow = activationAnimation.value * enabled;
    canvas.drawRRect(
      rect.shift(const Offset(0, 2)),
      Paint()
        ..color = HColors.primary.withValues(alpha: .22 * enabled)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
    );
    if (glow > 0) {
      canvas.drawRRect(
        rect.inflate(2),
        Paint()
          ..color = HColors.notebookYellow.withValues(alpha: glow * .5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }
    canvas.drawRRect(
      rect,
      Paint()
        ..color = Color.lerp(
          sliderTheme.disabledThumbColor,
          sliderTheme.thumbColor,
          enabled,
        )!,
    );
    canvas.drawRRect(
      rect.deflate(.5),
      Paint()
        ..color = Colors.white.withValues(alpha: .93 * enabled)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawRRect(
      rect.inflate(.5),
      Paint()
        ..color = HColors.primary.withValues(alpha: .24 * enabled)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }
}

/// Translucent top layer with an inset highlight and warm reflected light.
BoxDecoration glassLayer(Color tint, double radius, {bool glow = true}) =>
    BoxDecoration(
      color: tint.withValues(alpha: .85),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: Colors.white.withValues(alpha: .42)),
      boxShadow: glow
          ? [
              BoxShadow(
                color: HColors.notebookYellow.withValues(alpha: .16),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
              BoxShadow(
                color: HColors.primary.withValues(alpha: .10),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ]
          : null,
    );
