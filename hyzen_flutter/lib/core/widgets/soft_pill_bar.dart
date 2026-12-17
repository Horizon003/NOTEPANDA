import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import '../theme/tokens.dart';
import 'display_preferences.dart';

part 'expanding_dock.dart';

class SoftPillItem {
  const SoftPillItem({
    required this.label,
    required this.icon,
    required this.onTap,
    this.key,
    this.shortLabel,
    this.compactLabel,
  });
  final String label;

  /// The visual label, with [label] always retained for assistive technology.
  final String? shortLabel;

  /// The shortest name to try before switching to an icon on small screens.
  final String? compactLabel;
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
        fontSize: 13,
        letterSpacing: 0,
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
    if (expandSelected) {
      return _ExpandingDock(actions: items, selected: selectedIndex);
    }
    final density = UiDensity.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: LayoutBuilder(
          builder: (context, box) {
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
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainer,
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
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: scheme.inverseSurface,
                              borderRadius: const BorderRadius.all(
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
              child: IconTheme.merge(
                data: IconThemeData(
                  color: widget.selected
                      ? Theme.of(context).colorScheme.onInverseSurface
                      : Theme.of(context).colorScheme.onSurface,
                ),
                child: widget.item.icon,
              ),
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
                            ? Theme.of(context).colorScheme.onInverseSurface
                            : Theme.of(context).colorScheme.onSurface,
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
