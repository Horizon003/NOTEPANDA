import '../../../core/widgets/sliding_pills.dart';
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
  Widget build(BuildContext context) => SlidingPills<LibraryStatus>(
    labels: {for (final status in LibraryStatus.values) status: status.label},
    value: value,
    onChanged: onChanged,
  );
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
