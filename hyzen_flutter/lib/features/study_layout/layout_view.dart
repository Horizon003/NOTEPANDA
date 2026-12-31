import 'package:hyzen_pharmd/core/widgets/spot.dart';
import '../../core/widgets/notebook.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/surfaces.dart';
import 'layout.dart';

extension Destination on StudyAction {
  IconData get icon => switch (this) {
    StudyAction.notes => Iconsax.note_1_copy,
    StudyAction.special => Iconsax.book_1_copy,
    StudyAction.papers => Iconsax.teacher_copy,
    StudyAction.mcqs => Iconsax.task_square_copy,
    StudyAction.lectures => Iconsax.play_circle_copy,
    StudyAction.downloads => Iconsax.document_download_copy,
    StudyAction.search => Iconsax.search_normal_1_copy,
  };
  void open(BuildContext context) {
    switch (this) {
      case StudyAction.notes ||
          StudyAction.special ||
          StudyAction.mcqs ||
          StudyAction.papers:
        context.push('/study/$name');
      case StudyAction.lectures:
        context.push('/lectures');
      case StudyAction.downloads:
        context.go('/downloads');
      case StudyAction.search:
        context.go('/search', extra: true);
    }
  }
}

class StudyLayoutView extends StatelessWidget {
  const StudyLayoutView({
    super.key,
    required this.blocks,
    this.onSelect,
    this.selected,
    this.onMove,
    this.onResize,
    this.onSize,
  });
  final List<StudyBlock> blocks;
  final ValueChanged<StudyBlock>? onSelect;
  final String? selected;
  final void Function(StudyBlock, StudyBlock)? onMove;
  final ValueChanged<StudyBlock>? onResize, onSize;
  static double widthFor(StudyBlock b, double full, bool canSplit) {
    if (!canSplit) return full;
    final percent = b.widthPercent ?? b.span * 50;
    return (full + HSpace.sm) * percent / 100 - HSpace.sm;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final half = (box.maxWidth - HSpace.sm) / 2;
      final allowHalf = half >= MediaQuery.textScalerOf(context).scale(136);
      return Wrap(
        spacing: HSpace.sm,
        runSpacing: HSpace.sm,
        children: [
          for (final block in blocks)
            SizedBox(
              key: ValueKey('study-${block.id}'),
              width: widthFor(block, box.maxWidth, allowHalf),
              child: _placement(context, block, allowHalf, box.maxWidth),
            ),
        ],
      );
    },
  );

  Widget _placement(
    BuildContext context,
    StudyBlock block,
    bool canSplit,
    double full,
  ) {
    final tile = _tile(context, block);
    if (onMove == null) return tile;
    final active = selected == block.id;
    final frame = DragTarget<StudyBlock>(
      onWillAcceptWithDetails: (d) =>
          d.data != block && blocks.contains(d.data),
      onAcceptWithDetails: (d) => onMove!(d.data, block),
      builder: (ctx, candidates, _) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: HRadius.all(HRadius.md),
          border: candidates.isEmpty && !active
              ? Border.all(color: Theme.of(context).colorScheme.outlineVariant)
              : Border.all(
                  color: _usesNotebook(block)
                      ? HColors.ink
                      : HColors.notebookYellow,
                  width: 3,
                ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LongPressDraggable<StudyBlock>(
              data: block,
              feedback: Material(
                elevation: 3,
                borderRadius: HRadius.all(HRadius.sm),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 200),
                  child: Padding(
                    padding: const EdgeInsets.all(HSpace.sm),
                    child: Text(
                      block.title.isEmpty ? block.type.name : block.title,
                    ),
                  ),
                ),
              ),
              childWhenDragging: Opacity(opacity: .35, child: tile),
              child: onSize == null || block.type != StudyType.card
                  ? tile
                  : _EightHandles(
                      key: ValueKey(block.id),
                      block: block,
                      full: full,
                      canSplit: canSplit,
                      commit: onSize!,
                      child: tile,
                    ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Draggable<StudyBlock>(
                  data: block,
                  feedback: Material(
                    color: HColors.notebookYellow,
                    borderRadius: BorderRadius.circular(18),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        block.title,
                        style: const TextStyle(color: HColors.primary),
                      ),
                    ),
                  ),
                  child: const Tooltip(
                    message: 'Drag to move',
                    child: SizedBox.square(
                      dimension: 48,
                      child: Icon(Icons.drag_indicator),
                    ),
                  ),
                ),
                if (canSplit && onResize != null)
                  _WidthHandle(
                    expand: block.span == 1,
                    onResize: () => onResize!(block),
                    child: IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: HColors.notebookYellow,
                        foregroundColor: HColors.primary,
                        minimumSize: const Size.square(48),
                      ),
                      tooltip: active
                          ? (block.span == 1
                                ? 'Expand to full width'
                                : 'Reduce to half width')
                          : 'Resize ${block.title}',
                      onPressed: () => onResize!(block),
                      icon: Icon(
                        block.span == 1
                            ? Icons.open_in_full
                            : Icons.close_fullscreen,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    return frame;
  }

  bool _usesNotebook(StudyBlock b) =>
      b.type == StudyType.card && b.tone == StudyTone.yellow;

  Widget _tile(BuildContext context, StudyBlock b) {
    final t = Theme.of(context);
    final grid = _usesNotebook(b);
    final color = switch (b.tone) {
      StudyTone.mint => HColors.mint,
      StudyTone.lavender => HColors.lavender,
      StudyTone.blue => HColors.blue,
      StudyTone.peach => HColors.nudePeach,
      StudyTone.yellow => HColors.primarySoft,
      StudyTone.surface => t.colorScheme.surface,
    };
    final bg = t.brightness == Brightness.dark && b.tone != StudyTone.surface
        ? Color.lerp(t.colorScheme.surface, color, .15)!
        : color;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (b.action != null || b.type == StudyType.announcement) ...[
          SpotArt(switch (b.action) {
            StudyAction.notes => Spot.notes,
            StudyAction.special => Spot.special,
            StudyAction.papers => Spot.papers,
            StudyAction.mcqs => Spot.mcqs,
            StudyAction.downloads => Spot.downloads,
            StudyAction.search => Spot.search,
            StudyAction.lectures => Spot.presentation,
            null => Spot.bell,
          }, size: 40),
          const SizedBox(height: 8),
        ],
        Text(
          b.title,
          style: switch (b.type) {
            StudyType.banner || StudyType.header => t.textTheme.headlineSmall,
            StudyType.text => t.textTheme.bodyLarge,
            _ =>
              grid
                  ? t.textTheme.titleMedium?.copyWith(color: HColors.ink)
                  : t.textTheme.titleMedium,
          },
        ),
        if (b.subtitle.isNotEmpty) ...[
          const SizedBox(height: HSpace.xs),
          Text(
            b.subtitle,
            style: grid
                ? t.textTheme.bodyMedium?.copyWith(color: HColors.ink)
                : t.textTheme.bodyMedium,
          ),
        ],
      ],
    );
    final child = switch (b.type) {
      StudyType.spacer => const SizedBox(height: HSpace.xl),
      StudyType.divider => const Divider(),
      StudyType.button => FilledButton.icon(
        onPressed: () => b.action!.open(context),
        icon: Icon(b.action!.icon),
        label: Text(b.title),
      ),
      StudyType.header || StudyType.text => content,
      StudyType.card when grid => Notebook(
        padding: const EdgeInsets.all(HSpace.md),
        onTap: b.action == null ? null : () => b.action!.open(context),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: (b.minHeight ?? 96) - 32.0),
          child: content,
        ),
      ),
      _ => HCard(
        color: bg,
        shadow: false,
        padding: const EdgeInsets.all(HSpace.md),
        onTap: b.action == null ? null : () => b.action!.open(context),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: b.type == StudyType.card
                ? (b.minHeight ?? 96) - 32.0
                : 0,
          ),
          child: content,
        ),
      ),
    };
    if (onSelect == null) return child;
    return Semantics(
      selected: selected == b.id,
      button: true,
      label: 'Edit ${b.title}',
      child: InkWell(
        onTap: () => onSelect!(b),
        child: Container(
          constraints: const BoxConstraints(minHeight: HLayout.touchTarget),
          foregroundDecoration: BoxDecoration(
            borderRadius: HRadius.all(HRadius.md),
          ),
          child: ExcludeFocus(child: IgnorePointer(child: child)),
        ),
      ),
    );
  }
}

class _WidthHandle extends StatefulWidget {
  const _WidthHandle({
    required this.expand,
    required this.onResize,
    required this.child,
  });
  final bool expand;
  final VoidCallback onResize;
  final Widget child;
  @override
  State<_WidthHandle> createState() => _WidthHandleState();
}

class _WidthHandleState extends State<_WidthHandle> {
  double delta = 0;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onHorizontalDragStart: (_) => delta = 0,
    onHorizontalDragUpdate: (d) => delta += d.delta.dx,
    onHorizontalDragEnd: (_) {
      final distance =
          delta * (Directionality.of(context) == TextDirection.rtl ? -1 : 1);
      if (widget.expand ? distance >= 20 : distance <= -20) widget.onResize();
    },
    child: widget.child,
  );
}

class _EightHandles extends StatefulWidget {
  const _EightHandles({
    super.key,
    required this.block,
    required this.full,
    required this.canSplit,
    required this.commit,
    required this.child,
  });
  final StudyBlock block;
  final double full;
  final bool canSplit;
  final ValueChanged<StudyBlock> commit;
  final Widget child;
  @override
  State<_EightHandles> createState() => _HandleState();
}

class _HandleState extends State<_EightHandles> {
  static const points = [
    Alignment.topLeft,
    Alignment.topCenter,
    Alignment.topRight,
    Alignment.centerLeft,
    Alignment.centerRight,
    Alignment.bottomLeft,
    Alignment.bottomCenter,
    Alignment.bottomRight,
  ];
  Offset movement = Offset.zero;
  Alignment? active;
  double initialHeight = 0;
  int get width => widget.block.widthPercent ?? widget.block.span * 50;
  int get percent => widget.canSplit
      ? (width + movement.dx * 100 / (widget.full + HSpace.sm)).round().clamp(
          50,
          100,
        )
      : width;
  int get height => (initialHeight + movement.dy).round().clamp(96, 480);
  void finish() {
    final b = widget.block;
    final resized = b.change({
      if (movement.dx.abs() > 1 && widget.canSplit) ...{
        'widthPercent': percent,
        'span': percent == 50 ? 1 : 2,
      },
      if (movement.dy.abs() > 1) 'minHeight': height,
    });
    setState(() => active = null);
    if (resized.widthPercent != b.widthPercent ||
        resized.minHeight != b.minHeight) {
      widget.commit(resized);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      widget.child,
      if (active != null)
        Positioned.fill(
          child: IgnorePointer(
            child: OverflowBox(
              alignment: Alignment(-active!.x, -active!.y),
              minWidth: 0,
              maxWidth: widget.full,
              minHeight: 0,
              maxHeight: 600,
              child: Container(
                width: StudyLayoutView.widthFor(
                  widget.block.change({'widthPercent': percent}),
                  widget.full,
                  widget.canSplit,
                ),
                height: height.toDouble(),
                decoration: BoxDecoration(
                  color: HColors.notebookYellow.withValues(alpha: .24),
                  border: Border.all(width: 2, color: HColors.notebookYellow),
                  borderRadius: BorderRadius.circular(20),
                ),
                alignment: Alignment.center,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: HColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Text(
                      '$percent% · $height dp',
                      style: const TextStyle(color: HColors.notebookYellow),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      for (final point in points)
        Positioned.fill(
          child: Align(
            alignment: point,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                gestureSettings: const DeviceGestureSettings(touchSlop: 5),
              ),
              child: GestureDetector(
                dragStartBehavior: DragStartBehavior.down,
                key: ValueKey(
                  'size-${widget.block.id}-${points.indexOf(point)}',
                ),
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) {
                  initialHeight = context.size!.height;
                  movement = Offset.zero;
                  setState(() => active = point);
                },
                onPanUpdate: (d) => setState(
                  () => movement += Offset(
                    d.delta.dx * point.x,
                    d.delta.dy * point.y,
                  ),
                ),
                onPanEnd: (_) => finish(),
                onPanCancel: () => setState(() => active = null),
                child: SizedBox.square(
                  dimension: 32,
                  child: Align(
                    alignment: point,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: HColors.notebookYellow,
                        shape: BoxShape.circle,
                        border: Border.all(color: HColors.primary, width: 1.5),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
