import '../theme/lumen.dart';
import 'package:flutter/material.dart';
import '../theme/tokens.dart';

class SlidingPills<T> extends StatelessWidget {
  const SlidingPills({
    super.key,
    this.compact = false,
    required this.labels,
    required this.value,
    required this.onChanged,
  });
  final bool compact;
  final Map<T, String> labels;
  final T value;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge!.copyWith(
      fontWeight: FontWeight.w600,
    );
    final options = labels.keys.toList();
    return LayoutBuilder(
      builder: (context, box) {
        final widths = <double>[];
        for (final option in options) {
          final measure = TextPainter(
            text: TextSpan(text: labels[option]!, style: labelStyle),
            textScaler: MediaQuery.textScalerOf(context),
            textDirection: Directionality.of(context),
          )..layout();
          widths.add(
            (measure.width.ceilToDouble() + 14).clamp(48.0, double.infinity),
          );
          measure.dispose();
        }
        final room = box.maxWidth - 8;
        final spare = room - widths.reduce((a, b) => a + b);
        final stacked = spare < 0;
        if (!stacked) {
          for (var i = 0; i < widths.length; i++) {
            widths[i] += spare / options.length;
          }
        }
        Widget control(T option) {
          final active = option == value;
          return Semantics(
            selected: active,
            button: true,
            child: Material(
              animationDuration: Duration.zero,
              color: active && stacked
                  ? HColors.notebookYellow
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => onChanged(option),
                child: Container(
                  alignment: Alignment.center,
                  constraints: const BoxConstraints(minHeight: 48),
                  width: stacked ? room / 2 : widths[options.indexOf(option)],
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 4,
                  ),
                  child: Text(
                    labels[option]!,
                    textAlign: TextAlign.center,
                    style: labelStyle.copyWith(
                      color: active
                          ? HColors.primary
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return GestureDetector(
          onHorizontalDragEnd: (details) {
            final speed = details.primaryVelocity ?? 0;
            if (speed.abs() < 80) return;
            final forward =
                (speed < 0) ==
                (Directionality.of(context) == TextDirection.ltr);
            final next = options.indexOf(value) + (forward ? 1 : -1);
            if (next >= 0 && next < options.length) onChanged(options[next]);
          },
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: 4,
              vertical: compact ? 0 : 4,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(28),
            ),
            child: stacked
                ? Wrap(children: options.map(control).toList())
                : Stack(
                    children: [
                      AnimatedPositionedDirectional(
                        duration: HMotion.duration(
                          context,
                          const Duration(milliseconds: 240),
                        ),
                        curve: HMotion.curve,
                        start: widths
                            .take(options.indexOf(value))
                            .fold<double>(0, (a, b) => a + b),
                        top: compact ? 5 : 0,
                        bottom: compact ? 5 : 0,
                        width: widths[options.indexOf(value)],
                        child: DecoratedBox(
                          decoration: glassLayer(HColors.notebookYellow, 24),
                        ),
                      ),
                      Row(children: options.map(control).toList()),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
