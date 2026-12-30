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
  });
  final List<StudyBlock> blocks;
  final ValueChanged<StudyBlock>? onSelect;
  final String? selected;
  final void Function(StudyBlock, StudyBlock)? onMove;
  final ValueChanged<StudyBlock>? onResize;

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
              width: block.span == 1 && allowHalf ? half : box.maxWidth,
              child: _placement(context, block, allowHalf),
            ),
        ],
      );
    },
  );

  Widget _placement(BuildContext context, StudyBlock block, bool canSplit) {
    final tile = _tile(context, block);
    if (onMove == null) return tile;
    final active = selected == block.id;
    return DragTarget<StudyBlock>(
      onWillAcceptWithDetails: (d) =>
          d.data != block && blocks.contains(d.data),
      onAcceptWithDetails: (d) => onMove!(d.data, block),
      builder: (ctx, candidates, _) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: HRadius.all(HRadius.md),
          border: candidates.isEmpty && !active
              ? Border.all(color: Theme.of(context).colorScheme.outlineVariant)
              : Border.all(color: HColors.notebookYellow, width: 3),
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
              child: tile,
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
  }

  Widget _tile(BuildContext context, StudyBlock b) {
    final t = Theme.of(context);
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
          Icon(b.action?.icon ?? Iconsax.notification_copy, size: 26),
          const SizedBox(height: HSpace.md),
        ],
        Text(
          b.title,
          style: switch (b.type) {
            StudyType.banner || StudyType.header => t.textTheme.headlineSmall,
            StudyType.text => t.textTheme.bodyLarge,
            _ => t.textTheme.titleMedium,
          },
        ),
        if (b.subtitle.isNotEmpty) ...[
          const SizedBox(height: HSpace.xs),
          Text(b.subtitle, style: t.textTheme.bodyMedium),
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
      _ => HCard(
        color: bg,
        shadow: false,
        padding: const EdgeInsets.all(HSpace.md),
        onTap: b.action == null ? null : () => b.action!.open(context),
        child: content,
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
