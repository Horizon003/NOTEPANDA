import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../core/theme/tokens.dart';

/// Shared by author and recipient. Coordinates are fractions of the space
/// remaining after fitting each label. No device pixels are persisted.
class NoticeCanvas extends StatelessWidget {
  const NoticeCanvas({
    super.key,
    required this.picture,
    required this.design,
    required this.title,
    required this.subtitle,
    this.update,
    this.edit,
  });
  final Widget picture;
  final Map design;
  final String title, subtitle;
  final ValueChanged<Map<String, double>>? update;
  final ValueChanged<int>? edit;
  static const ratios = {
    '16:9': 16 / 9,
    '4:3': 4 / 3,
    '1:1': 1.0,
    '3:4': .75,
    '9:16': 9 / 16,
  };
  double read(String key, double fallback, double low, double high) {
    final v = design[key];
    return v is num && v.isFinite ? v.clamp(low, high).toDouble() : fallback;
  }

  @override
  Widget build(BuildContext context) {
    final ratio = ratios[design['ratio']] ?? 4 / 3;
    final zoom = read('zoom', 1, 1, 4);
    final x = read('x', 0, -1, 1), y = read('y', 0, -1, 1);
    // Capture short drags before the enclosing vertical list scrolls.
    return MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(gestureSettings: const DeviceGestureSettings(touchSlop: 5)),
      child: AspectRatio(
        aspectRatio: ratio,
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth, h = c.maxHeight;
            Widget caption(int i, String value) {
              final px = read('x$i', .5, 0, 1),
                  py = read('y$i', i == 0 ? .58 : .87, 0, 1);
              final size = read('size$i', i == 0 ? .076 : .049, .032, .13);
              final align = Alignment(px * 2 - 1, py * 2 - 1);
              final text = Container(
                padding: EdgeInsets.symmetric(
                  horizontal: w * .025,
                  vertical: w * .009,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .75),
                  borderRadius: BorderRadius.circular(w * .025),
                ),
                child: Text(
                  value,
                  textScaler: TextScaler.noScaling,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    height: 1.15,
                    fontSize: w * size,
                    color: i == 0 ? HColors.notebookYellow : Colors.white,
                    fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
              );
              return Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.all(w * .025),
                  child: Align(
                    alignment: align,
                    child: GestureDetector(
                      key: ValueKey('caption-$i'),
                      onTap: edit == null ? null : () => edit!(i),
                      dragStartBehavior: DragStartBehavior.down,
                      onPanUpdate: update == null
                          ? null
                          : (d) {
                              final box = d.localPosition;
                              if (!box.dx.isFinite) return;
                              update!({
                                'x$i': (px + d.delta.dx / w * 1.8)
                                    .clamp(0, 1)
                                    .toDouble(),
                                'y$i': (py + d.delta.dy / h * 1.25)
                                    .clamp(0, 1)
                                    .toDouble(),
                              });
                            },
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: w * .9,
                          maxHeight: h * .39,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: w * .90),
                            child: text,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            return ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    dragStartBehavior: DragStartBehavior.down,
                    onPanUpdate: update == null
                        ? null
                        : (d) => update!({
                            'x': (x - 2 * d.delta.dx / w)
                                .clamp(-1, 1)
                                .toDouble(),
                            'y': (y - 2 * d.delta.dy / h)
                                .clamp(-1, 1)
                                .toDouble(),
                          }),
                    child: Transform.scale(
                      scale: zoom,
                      alignment: Alignment(x, y),
                      child: picture,
                    ),
                  ),
                  if (title.trim().isNotEmpty) caption(0, title.trim()),
                  if (subtitle.trim().isNotEmpty) caption(1, subtitle.trim()),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
