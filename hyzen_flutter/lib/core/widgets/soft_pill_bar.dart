import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/tokens.dart';
import 'display_preferences.dart';

class SoftPillItem {
  const SoftPillItem({
    required this.label,
    required this.icon,
    required this.onTap,
    this.key,
    this.shortLabel,
  });
  final String label;
  final String? shortLabel;
  final Widget icon;
  final VoidCallback? onTap;
  final Key? key;
}

/// Shared pill controls, with opt-in expansion for the main navigation dock.
class SoftPillBar extends StatelessWidget {
  const SoftPillBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    this.showAllLabels = false,
    this.expandSelected = false,
  }) : assert(!expandSelected || !showAllLabels);
  static double labelledHeight(BuildContext context) =>
      (44 * UiDensity.of(context) + MediaQuery.textScalerOf(context).scale(11))
          .clamp(50.0, 74.0);

  /// Uses the same scaled line metrics as the expanding label and page inset.
  static double expandingHeight(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: 'Hg', style: _expandingLabelStyle(context)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout();
    final height = math.max(
      math.max(48.0, 48 * UiDensity.of(context)),
      painter.height + 16,
    );
    painter.dispose();
    return height;
  }

  static TextStyle _expandingLabelStyle(BuildContext context) =>
      Theme.of(context).textTheme.labelMedium!.copyWith(
        fontSize: 12,
        height: 1.2,
        fontWeight: FontWeight.w600,
      );

  final List<SoftPillItem> items;
  final int selectedIndex;
  final bool showAllLabels;

  /// Leaves the editor/scanner's fixed-slot modes unchanged by default.
  final bool expandSelected;
  @override
  Widget build(BuildContext context) {
    assert(items.length > 1);
    final density = UiDensity.of(context);
    return Material(
      color: const Color(0xFFF0F0F2),
      elevation: expandSelected ? 6 : 0,
      shadowColor: expandSelected ? const Color(0x2417161D) : null,
      shape: const StadiumBorder(side: BorderSide(color: Color(0xFFE0DEE5))),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: LayoutBuilder(
          builder: (context, box) {
            if (expandSelected) {
              return _ExpandingSlots(
                items: items,
                selectedIndex: selectedIndex,
              );
            }
            final slot = box.maxWidth / items.length;
            final selected = selectedIndex.clamp(0, items.length - 1);
            final height = showAllLabels
                ? labelledHeight(context)
                : (48 * density).clamp(48.0, 56.0);
            final labels =
                showAllLabels ||
                (slot >= 64 &&
                    MediaQuery.textScalerOf(context).scale(9) <= 9 * 1.3);
            return SizedBox(
              height: height,
              child: Stack(
                children: [
                  if (!showAllLabels)
                    Row(
                      children: [
                        for (final _ in items)
                          SizedBox(
                            width: slot,
                            height: height,
                            child: Center(
                              child: SizedBox.square(
                                dimension: (slot - 4).clamp(0.0, height - 4),
                                child: const DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  if (selectedIndex >= 0)
                    AnimatedAlign(
                      alignment: Alignment(
                        -1 + selected * 2 / (items.length - 1),
                        0,
                      ),
                      duration: HMotion.duration(
                        context,
                        const Duration(milliseconds: 220),
                      ),
                      curve: Curves.easeOutCubic,
                      child: SizedBox(
                        width: slot,
                        height: height,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              color: Color(0xFF17161D),
                              borderRadius: BorderRadius.all(
                                Radius.circular(28),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        SizedBox(
                          width: slot,
                          height: height,
                          child: Semantics(
                            key: items[i].key,
                            button: true,
                            enabled: items[i].onTap != null,
                            selected: i == selectedIndex,
                            label: items[i].label,
                            onTap: items[i].onTap,
                            child: Tooltip(
                              message: items[i].label,
                              excludeFromSemantics: true,
                              child: ExcludeSemantics(
                                child: _SoftSlot(
                                  item: items[i],
                                  selected: i == selectedIndex,
                                  labels: labels,
                                  showAllLabels: showAllLabels,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Animate a single allocation vector so interrupted transitions keep a fixed
/// total width. Apply it to the *current* constraints on every frame/resize.
class _SlotWeights {
  const _SlotWeights(this.values, this.disableAnimations);
  final List<double> values;
  // A preference change must also retarget an in-flight animation to zero
  // duration, without replacing the subtree and losing keyboard focus.
  final bool disableAnimations;

  @override
  bool operator ==(Object other) =>
      other is _SlotWeights &&
      disableAnimations == other.disableAnimations &&
      listEquals(values, other.values);
  @override
  int get hashCode => Object.hash(disableAnimations, Object.hashAll(values));
}

class _SlotWeightsTween extends Tween<_SlotWeights> {
  _SlotWeightsTween(_SlotWeights target) : super(begin: target, end: target);

  @override
  _SlotWeights transform(double t) {
    // A Shop toggle changes the vector length. Snap the geometry while keeping
    // the keyed destination elements (and their keyboard focus) alive. Handle
    // t == 0 here too: Tween.transform would otherwise return the old begin.
    if (begin!.values.length != end!.values.length) return end!;
    return _SlotWeights([
      for (var i = 0; i < end!.values.length; i++)
        begin!.values[i] + (end!.values[i] - begin!.values[i]) * t,
    ], end!.disableAnimations);
  }
}

class _ExpandingSlots extends StatelessWidget {
  const _ExpandingSlots({required this.items, required this.selectedIndex});
  final List<SoftPillItem> items;
  final int selectedIndex;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // Scrolling is only needed below the minimum usable safe-area width.
      // Never shrink a hit target just to fit more destinations.
      final width = math.max(constraints.maxWidth, items.length * 48.0 + 24);
      final compact = math.max(
        48.0,
        math.min(48 * UiDensity.of(context), (width - 24) / items.length),
      );
      final extra = width - compact * items.length;
      final height = SoftPillBar.expandingHeight(context);
      final target = _SlotWeights([
        for (var i = 0; i < items.length; i++) i == selectedIndex ? 1 : 0,
      ], MediaQuery.disableAnimationsOf(context));
      final slots = TweenAnimationBuilder<_SlotWeights>(
        tween: _SlotWeightsTween(target),
        duration: HMotion.duration(context, const Duration(milliseconds: 240)),
        curve: Curves.easeOutCubic,
        builder: (context, weights, _) => SizedBox(
          height: height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < items.length; i++)
                SizedBox(
                  key: ValueKey(items[i].key ?? items[i].label),
                  width: compact + extra * weights.values[i],
                  height: double.infinity,
                  child: _ExpandingSlot(
                    item: items[i],
                    selected: i == selectedIndex,
                    expansion: weights.values[i],
                  ),
                ),
            ],
          ),
        ),
      );
      if (width > constraints.maxWidth) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: width, child: slots),
        );
      }
      return slots;
    },
  );
}

class _ExpandingSlot extends StatefulWidget {
  const _ExpandingSlot({
    required this.item,
    required this.selected,
    required this.expansion,
  });
  final SoftPillItem item;
  final bool selected;
  final double expansion;

  @override
  State<_ExpandingSlot> createState() => _ExpandingSlotState();
}

class _ExpandingSlotState extends State<_ExpandingSlot> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.item.onTap != null;
    final foreground = Color.lerp(
      const Color(0xFF3D3B44),
      Colors.white,
      widget.expansion,
    )!;
    return Semantics(
      key: widget.item.key,
      container: true,
      button: true,
      enabled: enabled,
      selected: widget.selected,
      focusable: enabled,
      focused: _focused,
      label: widget.item.label,
      onTap: widget.item.onTap,
      child: Tooltip(
        message: widget.item.label,
        excludeFromSemantics: true,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: widget.item.onTap,
            canRequestFocus: enabled,
            customBorder: const StadiumBorder(),
            onFocusChange: (value) => setState(() => _focused = value),
            onHighlightChanged: (value) => setState(() => _pressed = value),
            child: AnimatedScale(
              scale: _pressed && !MediaQuery.disableAnimationsOf(context)
                  ? .97
                  : 1,
              duration: HMotion.duration(context, HMotion.fast),
              child: Container(
                margin: const EdgeInsets.all(2),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: ShapeDecoration(
                  color: Color.lerp(
                    Colors.white,
                    const Color(0xFF17161D),
                    widget.expansion,
                  ),
                  shape: StadiumBorder(
                    side: BorderSide(
                      width: 2,
                      color: _focused
                          ? (widget.selected ? Colors.white : HColors.focusInk)
                          : Colors.transparent,
                    ),
                  ),
                ),
                child: Opacity(
                  opacity: enabled ? 1 : .4,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconTheme.merge(
                        data: IconThemeData(color: foreground),
                        child: widget.item.icon,
                      ),
                      if (widget.expansion > 0) ...[
                        SizedBox(width: 6 * widget.expansion),
                        Expanded(
                          child: Opacity(
                            opacity: widget.expansion,
                            child: Text(
                              widget.item.shortLabel ?? widget.item.label,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: SoftPillBar._expandingLabelStyle(
                                context,
                              ).copyWith(color: foreground),
                            ),
                          ),
                        ),
                      ],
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

class _SoftSlot extends StatefulWidget {
  const _SoftSlot({
    required this.item,
    required this.selected,
    required this.labels,
    required this.showAllLabels,
  });
  final SoftPillItem item;
  final bool selected, labels, showAllLabels;
  @override
  State<_SoftSlot> createState() => _SoftSlotState();
}

class _SoftSlotState extends State<_SoftSlot> {
  bool _pressed = false;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: widget.item.onTap,
    customBorder: const StadiumBorder(),
    onHighlightChanged: (value) => setState(() => _pressed = value),
    child: AnimatedScale(
      scale: _pressed && !MediaQuery.disableAnimationsOf(context) ? .97 : 1,
      duration: HMotion.duration(context, HMotion.fast),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: HMotion.duration(context),
            curve: Curves.easeOutCubic,
            alignment:
                widget.labels && (widget.selected || widget.showAllLabels)
                ? const Alignment(0, -.43)
                : Alignment.center,
            child: Opacity(
              opacity: widget.item.onTap == null ? .4 : 1,
              child: widget.item.icon,
            ),
          ),
          if (widget.labels)
            Positioned(
              bottom: 4,
              left: 3,
              right: 3,
              child: AnimatedOpacity(
                duration: HMotion.duration(context),
                opacity: widget.item.onTap == null
                    ? .5
                    : (widget.selected || widget.showAllLabels ? 1 : 0),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.25,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      widget.item.shortLabel ?? widget.item.label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: widget.showAllLabels ? 11 : 9,
                        fontWeight: FontWeight.w600,
                        color: widget.selected
                            ? Colors.white
                            : const Color(0xFF3D3B44),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
