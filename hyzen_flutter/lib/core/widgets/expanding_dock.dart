part of 'soft_pill_bar.dart';

/// One spring, one set of weights. On interruption we continue at the currently
/// painted widths, including when a third destination is tapped mid-transition.
class _ExpandingDock extends StatefulWidget {
  const _ExpandingDock({required this.actions, required this.selected})
    : assert(actions.length > 1);
  final List<SoftPillItem> actions;
  final int selected;

  @override
  State<_ExpandingDock> createState() => _DockState();
}

class _DockState extends State<_ExpandingDock>
    with SingleTickerProviderStateMixin {
  late final _spring = AnimationController(vsync: this, value: 1);
  late List<double> _from = _target(widget);
  final _scroll = ScrollController();
  bool _reduced = false;

  // Under the minimum width, expose the selected tab on first layout,
  // after a resize, and after changes to the collection, including in RTL.
  void _revealSelection({bool animate = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_scroll.hasClients ||
          widget.selected < 0 ||
          widget.selected >= widget.actions.length) {
        return;
      }
      final position = _scroll.position;
      final offset =
          (HLayout.touchTarget * (widget.selected + .5) -
                  position.viewportDimension / 2)
              .clamp(0.0, position.maxScrollExtent);
      if (_reduced || !animate) {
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

  List<double> _target(_ExpandingDock config) => List.generate(
    config.actions.length,
    (i) => i == config.selected ? 1.0 : 0.0,
  );

  List<double> _weights(_ExpandingDock config) {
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
  void didUpdateWidget(_ExpandingDock oldWidget) {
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
            const SpringDescription(mass: 1, stiffness: 450, damping: 39),
            0,
            1,
            0,
            snapToEnd: true,
          ),
        );
      }
    }
    if (oldWidget.selected != widget.selected ||
        oldWidget.actions.length != widget.actions.length) {
      _revealSelection(animate: true);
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
    final height = SoftPillBar.expandingHeight(context);
    final density = UiDensity.of(context);
    return DecoratedBox(
      decoration: const ShapeDecoration(
        shape: StadiumBorder(),
        shadows: HShadow.lifted,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height / 2 + 6),
        child: BackdropFilter(
          enabled: !highContrast && !_reduced,
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: scheme.surface.withValues(
              alpha: highContrast || _reduced ? 1 : .84,
            ),
            shape: StadiumBorder(
              side: BorderSide(color: scheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: SizedBox(
                height: height,
                child: LayoutBuilder(
                  builder: (context, box) {
                    final width = math.max(
                      n * HLayout.touchTarget,
                      box.maxWidth,
                    );
                    // Allocate the same total space for every active item. The
                    // icon row stays stable even when labels differ in length.
                    final base = math.min(
                      (width / n - 30).clamp(
                        (HLayout.touchTarget * density).clamp(
                          HLayout.touchTarget,
                          56.0,
                        ),
                        56.0,
                      ),
                      math.max(HLayout.touchTarget, (width - 24) / n),
                    );
                    final spare = width - n * base;
                    final icon = width < 310 ? 24.0 : 27.0;
                    final scale = MediaQuery.textScalerOf(context);
                    final style = SoftPillBar._expandingLabelStyle(context)
                        .copyWith(
                          fontSize: width < 310 ? 12.0 : 14.0,
                          fontWeight: MediaQuery.boldTextOf(context)
                              ? FontWeight.bold
                              : FontWeight.w600,
                        );
                    (String, double) measure(SoftPillItem item) {
                      for (final label in [
                        item.shortLabel ?? item.label,
                        if (item.compactLabel != null) item.compactLabel!,
                      ]) {
                        final painter = TextPainter(
                          text: TextSpan(text: label, style: style),
                          textDirection: Directionality.of(context),
                          locale: Localizations.maybeLocaleOf(context),
                          textScaler: scale,
                          maxLines: 1,
                        )..layout();
                        final textWidth = painter.width.ceilToDouble() + 8;
                        final fits =
                            textWidth + icon + 10 <= spare + base &&
                            painter.height <= height - 8;
                        painter.dispose();
                        if (fits) return (label, textWidth);
                      }
                      return ('', 0.0);
                    }

                    final metrics = widget.actions.map(measure).toList();
                    final longest = metrics
                        .map((item) => item.$2)
                        .reduce(math.max);
                    final budget = math.min(
                      spare,
                      math.max(32.0, longest + 16),
                    );
                    final row = SizedBox(
                      width: width,
                      child: AnimatedBuilder(
                        animation: _spring,
                        builder: (context, _) {
                          final weights = _weights(widget);
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              for (int i = 0; i < n; i++)
                                SizedBox(
                                  key: ValueKey(
                                    widget.actions[i].key ??
                                        widget.actions[i].label,
                                  ),
                                  width: base + budget * weights[i],
                                  height: height,
                                  child: _DockButton(
                                    item: widget.actions[i],
                                    selected: i == widget.selected,
                                    weight: weights[i],
                                    label: metrics[i].$1,
                                    labelSpace: metrics[i].$2 * weights[i],
                                    style: style,
                                    iconSize: icon,
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    );
                    if (width <= box.maxWidth) return row;
                    _revealSelection();
                    return SingleChildScrollView(
                      controller: _scroll,
                      scrollDirection: Axis.horizontal,
                      child: row,
                    );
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
  final SoftPillItem item;
  final bool selected;
  final double weight, labelSpace, iconSize;
  final String label;
  final TextStyle style;

  @override
  State<_DockButton> createState() => _DockButtonState();
}

class _DockButtonState extends State<_DockButton> {
  bool _pressed = false;
  bool _focused = false;
  void _activate() {
    if (!widget.selected) HapticFeedback.selectionClick();
    widget.item.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final title = widget.item.label;
    final enabled = widget.item.onTap != null;
    final w = widget.weight;
    final highlight = c.primaryFixed.withValues(alpha: w);
    final background = Color.alphaBlend(highlight, c.surface);
    final ink =
        ThemeData.estimateBrightnessForColor(background) == Brightness.dark
        ? c.onSurface
        : c.onPrimaryFixed;
    return Semantics(
      key: widget.item.key,
      label: title,
      selected: widget.selected,
      button: true,
      container: true,
      enabled: enabled,
      focusable: enabled,
      focused: enabled && _focused,
      onTap: enabled ? _activate : null,
      child: Tooltip(
        message: title,
        excludeFromSemantics: true,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: enabled ? _activate : null,
            canRequestFocus: enabled,
            onFocusChange: (value) => setState(() => _focused = value),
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
                  color: highlight,
                  shape: StadiumBorder(
                    side: enabled && _focused
                        ? BorderSide(
                            color: ink,
                            width: 2,
                            strokeAlign: BorderSide.strokeAlignInside,
                          )
                        : BorderSide.none,
                  ),
                ),
                child: Opacity(
                  opacity: enabled ? 1 : .45,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox.square(
                        dimension: widget.iconSize,
                        child: IconTheme.merge(
                          data: IconThemeData(
                            color: ink,
                            size: widget.iconSize,
                          ),
                          child: Transform.scale(
                            scale: .92 + .08 * w,
                            child: widget.item.icon,
                          ),
                        ),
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
      ),
    );
  }
}
