import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';
import 'panda_icon.dart';

class DockAction {
  const DockAction(
    this.mark,
    this.label,
    this.onTap, {
    this.key,
    this.compact,
    this.tooltip,
  });
  final PandaMark mark;
  final String label;
  final String? tooltip, compact;
  final Key? key;
  final VoidCallback onTap;
}

/// One spring, one set of weights. On interruption we continue at the currently
/// painted widths, including when a third destination is tapped mid-transition.
class ExpandingDock extends StatefulWidget {
  const ExpandingDock({
    super.key,
    required this.actions,
    required this.selected,
  }) : assert(actions.length > 1);
  final List<DockAction> actions;
  final int selected;
  static const height = 60.0;

  @override
  State<ExpandingDock> createState() => _ExpandingDockState();
}

class _ExpandingDockState extends State<ExpandingDock>
    with SingleTickerProviderStateMixin {
  late final _spring = AnimationController(vsync: this, value: 1);
  late List<double> _from = _target(widget);
  final _scroll = ScrollController();
  bool _reduced = false;

  List<double> _target(ExpandingDock config) => List.generate(
    config.actions.length,
    (i) => i == config.selected ? 1.0 : 0.0,
  );

  List<double> _weights(ExpandingDock config) {
    final end = _target(config);
    return List.generate(
      end.length,
      (i) => _from[i] + (end[i] - _from[i]) * _spring.value,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced && _spring.isAnimating) _spring.value = 1;
  }

  @override
  void didUpdateWidget(ExpandingDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.actions.length != widget.actions.length) {
      _from = _target(widget);
      _spring.value = 1;
    } else if (oldWidget.selected != widget.selected) {
      _from = _weights(oldWidget);
      if (_reduced) {
        _spring.value = 1;
      } else {
        _spring.animateWith(
          SpringSimulation(
            const SpringDescription(mass: 1, stiffness: 520, damping: 45),
            0,
            1,
            0,
            snapToEnd: true,
          ),
        );
      }
    }
    if (widget.selected >= 0 && oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        final position = _scroll.position;
        final offset =
            (48 * (widget.selected + .5) - position.viewportDimension / 2)
                .clamp(0.0, position.maxScrollExtent);
        if (_reduced) {
          _scroll.jumpTo(offset);
        } else {
          _scroll.animateTo(
            offset,
            duration: HMotion.medium,
            curve: HMotion.curve,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _spring.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final highContrast = MediaQuery.highContrastOf(context);
    final n = widget.actions.length;
    return DecoratedBox(
      decoration: const ShapeDecoration(
        shape: StadiumBorder(),
        shadows: [
          BoxShadow(
            color: Color(0x171B1734),
            blurRadius: 22,
            offset: Offset(0, 7),
          ),
          BoxShadow(
            color: Color(0x0A1B1734),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ExpandingDock.height / 2),
        child: BackdropFilter(
          enabled: !highContrast && !_reduced,
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: scheme.surface.withValues(
              alpha: highContrast || _reduced ? 1 : .93,
            ),
            shape: StadiumBorder(
              side: BorderSide(color: scheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: SizedBox(
                height: 48,
                child: LayoutBuilder(
                  builder: (context, box) {
                    final width = math.max(n * 48.0, box.maxWidth);
                    final spare = width - n * 48.0;
                    final scale = MediaQuery.textScalerOf(context);
                    final style = Theme.of(context).textTheme.labelLarge!
                        .copyWith(
                          fontSize: width < 310 ? 12 : 13,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                          letterSpacing: 0,
                        );
                    (String, double) measure(DockAction item) {
                      for (final label in [
                        item.label,
                        if (item.compact != null) item.compact!,
                      ]) {
                        final painter = TextPainter(
                          text: TextSpan(text: label, style: style),
                          textDirection: Directionality.of(context),
                          textScaler: scale,
                          maxLines: 1,
                        )..layout();
                        final extra = painter.width.ceilToDouble() + 8;
                        final fits = extra <= spare && painter.height <= 40;
                        painter.dispose();
                        if (fits) return (label, extra);
                      }
                      return ('', 0.0);
                    }

                    final metrics = widget.actions.map(measure).toList();
                    final row = SizedBox(
                      width: width,
                      child: AnimatedBuilder(
                        animation: _spring,
                        builder: (context, _) {
                          final weights = _weights(widget);
                          final extra = List.generate(
                            n,
                            (i) => metrics[i].$2 * weights[i],
                          );
                          final base =
                              (width -
                                  extra.fold<double>(0, (sum, v) => sum + v)) /
                              n;
                          return Row(
                            children: [
                              for (int i = 0; i < n; i++)
                                SizedBox(
                                  width: base + extra[i],
                                  height: 48,
                                  child: _DockButton(
                                    item: widget.actions[i],
                                    selected: i == widget.selected,
                                    weight: weights[i],
                                    label: metrics[i].$1,
                                    labelSpace: extra[i],
                                    style: style,
                                    iconSize: width < 300 ? 21 : 23,
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    );
                    return width > box.maxWidth
                        ? SingleChildScrollView(
                            controller: _scroll,
                            scrollDirection: Axis.horizontal,
                            child: row,
                          )
                        : row;
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockButton extends StatefulWidget {
  const _DockButton({
    required this.item,
    required this.selected,
    required this.weight,
    required this.label,
    required this.labelSpace,
    required this.style,
    required this.iconSize,
  });
  final DockAction item;
  final bool selected;
  final double weight, labelSpace, iconSize;
  final String label;
  final TextStyle style;

  @override
  State<_DockButton> createState() => _DockButtonState();
}

class _DockButtonState extends State<_DockButton> {
  bool _pressed = false;
  void _activate() {
    if (!widget.selected) HapticFeedback.selectionClick();
    widget.item.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final title = widget.item.tooltip ?? widget.item.label;
    final w = widget.weight;
    final ink = w < .5 ? c.onSurface : c.onInverseSurface;
    return Semantics(
      key: widget.item.key,
      label: title,
      selected: widget.selected,
      button: true,
      onTap: _activate,
      child: Tooltip(
        message: title,
        excludeFromSemantics: true,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: _activate,
            customBorder: const StadiumBorder(),
            splashFactory: NoSplash.splashFactory,
            onHighlightChanged: (value) => setState(() => _pressed = value),
            child: AnimatedScale(
              duration: HMotion.duration(context),
              scale: _pressed && !MediaQuery.disableAnimationsOf(context)
                  ? .96
                  : 1,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: c.inverseSurface.withValues(alpha: w),
                  shape: const StadiumBorder(),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    PandaIcon(
                      widget.item.mark,
                      color: ink,
                      size: widget.iconSize,
                    ),
                    if (widget.labelSpace > 0)
                      SizedBox(
                        width: widget.labelSpace,
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: AlignmentDirectional.centerStart,
                            minWidth: 0,
                            maxWidth: double.infinity,
                            child: Opacity(
                              opacity: Curves.easeInOut.transform(
                                ((w - .25) / .75).clamp(0.0, 1.0),
                              ),
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: 7,
                                ),
                                child: Text(
                                  widget.label,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: widget.style.copyWith(color: ink),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
