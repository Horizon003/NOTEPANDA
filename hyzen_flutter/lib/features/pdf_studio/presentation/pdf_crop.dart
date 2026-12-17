import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter/material.dart';

import '../data/studio_pdf_engine.dart';

/// Crop coordinates are relative to the original rendered page. The PDF engine
/// maps this box to the PDF user space even for non-zero origins and rotation.
Future<Rect?> cropStudioPage(BuildContext context, StudioPage page) async {
  final preview = await StudioPdfEngine.renderPage(page.path, page.index);
  if (!context.mounted) return null;
  var rect = page.crop ?? const Rect.fromLTRB(.05, .05, .95, .95);
  return showDialog<Rect>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, update) {
        final scheme = Theme.of(dialog).colorScheme;
        return Dialog.fullscreen(
          child: SafeArea(
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Cancel crop',
                      onPressed: () => Navigator.pop(dialog),
                      icon: const Icon(Iconsax.close_circle_copy),
                    ),
                    Expanded(
                      child: Text(
                        'Crop page',
                        style: Theme.of(dialog).textTheme.titleLarge,
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          update(() => rect = const Rect.fromLTWH(0, 0, 1, 1)),
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(26),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: preview.width / preview.height,
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final w = box.maxWidth, h = box.maxHeight;
                            final bounds = Rect.fromLTRB(
                              rect.left * w,
                              rect.top * h,
                              rect.right * w,
                              rect.bottom * h,
                            );
                            Widget handle(bool left, bool top) {
                              void move(double dx, double dy) => update(() {
                                rect = Rect.fromLTRB(
                                  left
                                      ? (rect.left + dx).clamp(
                                          0.0,
                                          rect.right - .1,
                                        )
                                      : rect.left,
                                  top
                                      ? (rect.top + dy).clamp(
                                          0.0,
                                          rect.bottom - .1,
                                        )
                                      : rect.top,
                                  left
                                      ? rect.right
                                      : (rect.right + dx).clamp(
                                          rect.left + .1,
                                          1.0,
                                        ),
                                  top
                                      ? rect.bottom
                                      : (rect.bottom + dy).clamp(
                                          rect.top + .1,
                                          1.0,
                                        ),
                                );
                              });
                              return Positioned(
                                left: (left ? bounds.left : bounds.right) - 24,
                                top: (top ? bounds.top : bounds.bottom) - 24,
                                child: Semantics(
                                  label:
                                      '${top ? 'Top' : 'Bottom'} ${left ? 'left' : 'right'} crop corner',
                                  onIncrease: () =>
                                      move(left ? -.01 : .01, top ? -.01 : .01),
                                  onDecrease: () =>
                                      move(left ? .01 : -.01, top ? .01 : -.01),
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onPanUpdate: (d) =>
                                        move(d.delta.dx / w, d.delta.dy / h),
                                    child: SizedBox.square(
                                      dimension: 48,
                                      child: Center(
                                        child: Container(
                                          width: 19,
                                          height: 19,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: scheme.primary,
                                            border: Border.all(
                                              width: 2,
                                              color: scheme.onPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }

                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned.fill(
                                  child: Image.memory(
                                    preview.bytes,
                                    fit: BoxFit.fill,
                                    gaplessPlayback: true,
                                  ),
                                ),
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: _CropMask(bounds),
                                  ),
                                ),
                                for (final left in [true, false])
                                  for (final top in [true, false])
                                    handle(left, top),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: FilledButton(
                    onPressed: () => Navigator.pop(dialog, rect),
                    child: const Text('Apply crop'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _CropMask extends CustomPainter {
  const _CropMask(this.bounds);
  final Rect bounds;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRect(bounds),
      Paint()..color = Colors.black54,
    );
    canvas.drawRect(
      bounds,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.white
        ..strokeWidth = 2,
    );
    canvas.drawRect(
      bounds,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.black54,
    );
  }

  @override
  bool shouldRepaint(_CropMask oldDelegate) => bounds != oldDelegate.bounds;
}
