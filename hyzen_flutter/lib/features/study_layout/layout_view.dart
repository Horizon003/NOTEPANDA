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
  });
  final List<StudyBlock> blocks;
  final ValueChanged<StudyBlock>? onSelect;
  final String? selected;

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
              child: _tile(context, block),
            ),
        ],
      );
    },
  );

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
            border: selected == b.id
                ? Border.all(color: t.colorScheme.onSurface, width: 2)
                : null,
          ),
          child: ExcludeFocus(child: IgnorePointer(child: child)),
        ),
      ),
    );
  }
}
