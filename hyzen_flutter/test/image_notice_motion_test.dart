import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/features/notifications/image_notice.dart';

void main() {
  testWidgets('notice shrinks toward the measured notification button', (
    tester,
  ) async {
    const url = 'https://example.test/notice.png';
    final bell = GlobalKey();
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.blue, BlendMode.src);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(160, 100);
    picture.dispose();
    final provider = ResizeImage.resizeIfNeeded(
      1440,
      null,
      const NetworkImage(url),
    );
    final key = await provider.obtainKey(ImageConfiguration.empty);
    PaintingBinding.instance.imageCache.putIfAbsent(
      key,
      () => OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image))),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomLeft,
            child: Builder(
              builder: (context) => IconButton(
                key: bell,
                icon: const Icon(Icons.notifications),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => ImageNotice(
                    url: url,
                    description: 'Notice',
                    closeTarget: bell,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(bell));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close announcement'));
    await tester.pump();
    final scale = find.descendant(
      of: find.byType(ImageNotice),
      matching: find.byType(AnimatedScale),
    );
    final rect = tester.getRect(scale);
    final pivot = tester
        .widget<AnimatedScale>(scale)
        .alignment
        .withinRect(rect);
    expect((pivot - tester.getCenter(find.byKey(bell))).distance, lessThan(1));
    await tester.pumpAndSettle();
    expect(find.byType(ImageNotice), findsNothing);
  });
}
