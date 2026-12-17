import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/material.dart';

import '../../../core/widgets/panda_icon.dart';
import '../../../core/theme/tokens.dart';

/// Lazy page thumbnails with long-press drag targets; large images are never
/// decoded by the grid itself. The owning draft persists every move.
class PageGrid extends StatelessWidget {
  const PageGrid({
    super.key,
    required this.count,
    required this.image,
    required this.identity,
    required this.onMove,
    this.selected = const {},
    this.onSelect,
    this.onEdit,
    this.onRotate,
    this.onRemove,
    this.sliver = false,
    this.canMove = true,
  });
  final int count;
  final bool sliver, canMove;
  final Widget Function(int) image;
  final Object Function(int) identity;
  final void Function(int, int) onMove;
  final Set<int> selected;
  final void Function(int)? onSelect, onEdit, onRotate, onRemove;
  Future<void> _moveTo(BuildContext context, int index) async {
    final form = GlobalKey<FormState>();
    String number = '';
    final result = await showDialog<int>(
      context: context,
      builder: (dialog) {
        void move() {
          if (form.currentState!.validate()) {
            Navigator.pop(dialog, int.parse(number) - 1);
          }
        }

        return AlertDialog(
          scrollable: true,
          title: Text('Move page ${index + 1}'),
          content: Form(
            key: form,
            child: TextFormField(
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'New position',
                hintText: '1–$count',
                errorMaxLines: 2,
              ),
              onChanged: (text) => number = text.trim(),
              onFieldSubmitted: (_) => move(),
              validator: (_) {
                final destination = int.tryParse(number);
                return destination != null &&
                        destination >= 1 &&
                        destination <= count
                    ? null
                    : 'Choose a position from 1 to $count';
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(onPressed: move, child: const Text('Move')),
          ],
        );
      },
    );
    if (result != null && result != index && context.mounted) {
      onMove(index, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final grid = SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          final large = MediaQuery.textScalerOf(context).scale(1) > 1.4;
          final minimum = large ? 186.0 : 152.0;
          return SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount:
                  ((constraints.crossAxisExtent + 16) / (minimum + 16))
                      .floor()
                      .clamp(1, 6),
              mainAxisExtent: large ? 306 : 262,
              mainAxisSpacing: 18,
              crossAxisSpacing: 16,
            ),
            itemCount: count,
            itemBuilder: (c, i) {
              final scheme = Theme.of(c).colorScheme;
              final card = Semantics(
                selected: onSelect == null ? null : selected.contains(i),
                child: Material(
                  color: scheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: selected.contains(i)
                          ? scheme.primary
                          : scheme.outlineVariant,
                      width: selected.contains(i) ? 2 : 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onSelect != null
                        ? () => onSelect!(i)
                        : onEdit != null
                        ? () => onEdit!(i)
                        : canMove && count > 1
                        ? () => _moveTo(c, i)
                        : null,
                    child: Column(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: image(i),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Page ${i + 1}',
                                  style: Theme.of(c).textTheme.labelSmall,
                                ),
                              ),
                              if (canMove && count > 1)
                                IconButton(
                                  tooltip: 'Move page ${i + 1}',
                                  icon: const PandaIcon(
                                    PandaMark.reorder,
                                    size: 20,
                                  ),
                                  onPressed: () => _moveTo(c, i),
                                ),
                              if (onSelect != null)
                                Icon(
                                  selected.contains(i)
                                      ? Iconsax.tick_circle_copy
                                      : Icons.radio_button_unchecked_rounded,
                                  color: selected.contains(i)
                                      ? scheme.primary
                                      : scheme.outline,
                                  size: 22,
                                ),
                            ],
                          ),
                        ),
                        if (onEdit != null ||
                            onRotate != null ||
                            onRemove != null)
                          Wrap(
                            alignment: WrapAlignment.center,
                            children: [
                              if (onEdit != null)
                                IconButton(
                                  tooltip: 'Crop / filter page ${i + 1}',
                                  icon: const PandaIcon(
                                    PandaMark.crop,
                                    size: 20,
                                  ),
                                  onPressed: () => onEdit!(i),
                                ),
                              if (onRotate != null)
                                IconButton(
                                  tooltip: 'Rotate page ${i + 1}',
                                  icon: const PandaIcon(
                                    PandaMark.rotate,
                                    size: 20,
                                  ),
                                  onPressed: () => onRotate!(i),
                                ),
                              if (onRemove != null)
                                IconButton(
                                  tooltip: 'Remove page ${i + 1}',
                                  icon: const PandaIcon(
                                    PandaMark.trash,
                                    size: 20,
                                  ),
                                  onPressed: () => onRemove!(i),
                                ),
                            ],
                          )
                        else
                          const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),
              );
              if (!canMove || count < 2) {
                return KeyedSubtree(key: ValueKey(identity(i)), child: card);
              }
              final scroller = EdgeDraggingAutoScroller(
                Scrollable.of(c),
                velocityScalar: 12,
              );
              return DragTarget<int>(
                key: ValueKey(identity(i)),
                onWillAcceptWithDetails: (d) => d.data != i,
                onAcceptWithDetails: (d) => onMove(d.data, i),
                builder: (_, candidates, __) => AnimatedScale(
                  scale: candidates.isEmpty || MediaQuery.disableAnimationsOf(c)
                      ? 1
                      : 1.04,
                  duration: HMotion.duration(c),
                  child: LongPressDraggable<int>(
                    data: i,
                    maxSimultaneousDrags: 1,
                    onDragUpdate: (details) =>
                        scroller.startAutoScrollIfNecessary(
                          Rect.fromCenter(
                            center: details.globalPosition,
                            width: 1,
                            height: 84,
                          ),
                        ),
                    onDragEnd: (_) => scroller.stopAutoScroll(),
                    onDragCompleted: scroller.stopAutoScroll,
                    onDraggableCanceled: (_, _) => scroller.stopAutoScroll(),
                    feedback: SizedBox(
                      width: 125,
                      height: 170,
                      child: Material(
                        elevation: 5,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: image(i),
                        ),
                      ),
                    ),
                    childWhenDragging: Opacity(opacity: .25, child: card),
                    child: card,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
    return sliver ? grid : CustomScrollView(slivers: [grid]);
  }
}
