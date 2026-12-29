import 'package:flutter/material.dart';
import '../../../core/theme/tokens.dart';
import '../domain/download_record.dart';

enum LibraryStatus {
  all('All'),
  saved('Saved'),
  pending('In progress'),
  failed('Failed');

  const LibraryStatus(this.label);
  final String label;

  bool accepts(DownloadRecord record) => switch (this) {
    all => true,
    saved => record.isAvailableOffline,
    pending =>
      record.status == DownloadStatus.downloading ||
          record.status == DownloadStatus.paused,
    failed => record.status == DownloadStatus.failed,
  };
}

/// A single moving highlight for the library. At large type sizes the labels
/// wrap into a second row instead of shrinking or hiding an option.
class DownloadFilters extends StatelessWidget {
  const DownloadFilters({
    super.key,
    required this.value,
    required this.onChanged,
  });
  final LibraryStatus value;
  final ValueChanged<LibraryStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge!.copyWith(
      fontWeight: FontWeight.w600,
    );
    const options = LibraryStatus.values;
    return LayoutBuilder(
      builder: (context, box) {
        final widths = <double>[];
        for (final option in options) {
          final measure = TextPainter(
            text: TextSpan(text: option.label, style: labelStyle),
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
        Widget control(LibraryStatus option) {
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
                  width: stacked ? room / 2 : widths[option.index],
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 4,
                  ),
                  child: Text(
                    option.label,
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

        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(28),
          ),
          child: stacked
              ? Wrap(children: options.map(control).toList())
              : Stack(
                  children: [
                    AnimatedPositionedDirectional(
                      duration: HMotion.duration(context, HMotion.medium),
                      curve: HMotion.curve,
                      start: widths
                          .take(value.index)
                          .fold<double>(0, (a, b) => a + b),
                      top: 0,
                      bottom: 0,
                      width: widths[value.index],
                      child: const DecoratedBox(
                        decoration: ShapeDecoration(
                          color: HColors.notebookYellow,
                          shape: StadiumBorder(),
                        ),
                      ),
                    ),
                    Row(children: options.map(control).toList()),
                  ],
                ),
        );
      },
    );
  }
}

class TransferDetails extends StatelessWidget {
  const TransferDetails({
    super.key,
    required this.record,
    required this.onPause,
    required this.onRetry,
  });
  final DownloadRecord record;
  final VoidCallback onPause, onRetry;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final active = record.status == DownloadStatus.downloading;
    final paused = record.status == DownloadStatus.paused;
    final total = record.totalBytes;
    final fraction = total != null && total > 0
        ? (record.sizeBytes / total).clamp(0.0, 1.0)
        : null;
    final status = paused
        ? 'Paused'
        : active
        ? 'Downloading'
        : 'Interrupted';
    final bytes = formatBytes(record.sizeBytes);
    final action = active
        ? 'Pause'
        : paused
        ? 'Resume'
        : 'Retry';
    final detail = active
        ? record.transferDetail
        : paused
        ? (fraction == null
              ? '$bytes received'
              : '$bytes of ${formatBytes(total!)}')
        : 'Download again to read offline.';
    final percent = fraction == null || (!active && !paused)
        ? ''
        : ' · ${(fraction * 100).floor()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$status$percent',
          style: t.textTheme.labelLarge?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (active || paused) ...[
          const SizedBox(height: 8),
          if (fraction != null ||
              (active && !MediaQuery.disableAnimationsOf(context)))
            LinearProgressIndicator(
              value: fraction,
              minHeight: 7,
              semanticsLabel: '${record.title} download',
              backgroundColor: t.colorScheme.surfaceContainerHighest,
              color: HColors.notebookYellow,
              borderRadius: BorderRadius.circular(8),
            ),
        ],
        const SizedBox(height: 6),
        Text(detail, style: t.textTheme.bodySmall),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: active ? onPause : onRetry,
          child: Text(action),
        ),
      ],
    );
  }
}
