import '../../../core/theme/tokens.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/material.dart';
import 'scan_pdf_screen.dart';

class ScanReviewPanel extends StatelessWidget {
  const ScanReviewPanel({
    super.key,
    required this.pages,
    required this.selected,
    required this.onSelected,
  });

  final List<String> pages;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 250,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Page ${selected + 1} of ${pages.length}',
                  style: theme.textTheme.labelLarge,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'Previous page',
                onPressed: selected > 0 ? () => onSelected(selected - 1) : null,
                icon: const Icon(Iconsax.arrow_left_2_copy),
              ),
              IconButton(
                tooltip: 'Next page',
                onPressed: selected + 1 < pages.length
                    ? () => onSelected(selected + 1)
                    : null,
                icon: const Icon(Iconsax.arrow_right_3_copy),
              ),
            ],
          ),
          Expanded(
            child: GestureDetector(
              onHorizontalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;
                if (velocity < -80 && selected + 1 < pages.length) {
                  onSelected(selected + 1);
                }
                if (velocity > 80 && selected > 0) onSelected(selected - 1);
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ColoredBox(
                  color: theme.colorScheme.surface,
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    child: Center(
                      key: ValueKey(pages[selected]),
                      child: ScanPageImage(path: pages[selected]),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: pages.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, index) => InkWell(
                onTap: () => onSelected(index),
                borderRadius: BorderRadius.circular(7),
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  width: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: index == selected
                          ? HColors.notebookYellow
                          : theme.colorScheme.outlineVariant,
                      width: index == selected ? 2 : 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ScanPageImage(path: pages[index]),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
