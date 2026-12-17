import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Record painted Flutter frames on the widget test clock. This documents the
/// transition geometry, not real device latency or frame rate.
Future<void> recordWorkspaceMotion(WidgetTester tester) async {
  final folder = Directory('build/workspace-frames');
  await tester.runAsync(() => folder.create(recursive: true));
  final root = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('qa-app')),
  );
  var frame = 0;
  Future<void> paint(int count, {bool hold = false}) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(microseconds: 33333));
      final repeats = hold ? count : 1;
      await tester.runAsync(() async {
        final image = await root.toImage(pixelRatio: 2);
        try {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          final bytes = png!.buffer.asUint8List();
          for (var copy = 0; copy < repeats; copy++) {
            final name = (frame++).toString().padLeft(4, '0');
            await File('${folder.path}/$name.png').writeAsBytes(bytes);
          }
        } finally {
          image.dispose();
        }
      });
      expect(tester.takeException(), isNull);
      if (hold) break;
    }
  }

  Future<void> touch(Finder finder) async {
    final pointer = await tester.startGesture(tester.getCenter(finder));
    await paint(3);
    await pointer.up();
    await tester.pump();
    await paint(17);
    await tester.pumpAndSettle();
  }

  Finder key(String id) => find.byKey(ValueKey(id));
  await paint(22, hold: true);
  for (final id in ['tools', 'files']) {
    await touch(key('workspace-$id'));
    await paint(27, hold: true);
    await touch(find.byTooltip('Close'));
    await paint(10, hold: true);
  }
  await touch(find.text('Projects'));
  expect(find.text('Workspace files (2)'), findsOneWidget);
  await paint(22, hold: true);
  await touch(find.text('All'));
  await paint(12, hold: true);
  for (final id in ['study', 'downloads', 'office']) {
    await touch(key('dock-$id'));
    await paint(15, hold: true);
  }
  expect(find.text('Your Workspace'), findsOneWidget);
  await paint(14, hold: true);
  debugPrint('Captured $frame Workspace frames at 30 fps');
}
