import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/app/providers.dart';
import 'package:hyzen_pharmd/core/theme/app_theme.dart';
import 'package:hyzen_pharmd/core/widgets/coach_pose.dart';
import 'package:hyzen_pharmd/features/admin/data/admin_repository.dart';
import 'package:hyzen_pharmd/features/admin/presentation/push_center.dart';
import 'package:hyzen_pharmd/features/notifications/image_notice.dart';
import 'package:hyzen_pharmd/features/notifications/notice_canvas.dart';
import 'package:hyzen_pharmd/features/study_layout/layout.dart';
import 'package:hyzen_pharmd/features/study_layout/layout_view.dart';
import 'package:hyzen_pharmd/features/study_progress/live_pill.dart';
import 'package:hyzen_pharmd/features/study_progress/alert_picker.dart';

class _Repository extends Fake implements AdminRepository {
  Map? notice;
  @override
  Future<void> patch(String key, Map<String, dynamic> updates) async {
    expect(key, 'pw_settings');
    notice = updates['fullScreenNotice'];
  }
}

void main() {
  test('OLED uses pure black with raised surfaces and yellow actions', () {
    final t = AppTheme.dark();
    expect(t.scaffoldBackgroundColor, Colors.black);
    expect(t.colorScheme.surface, isNot(Colors.black));
    expect(t.colorScheme.primaryFixed, const Color(0xffffda53));
  });
  testWidgets(
    'all eight handles independently commit bounded width and height',
    (tester) async {
      const card = StudyBlock(
        id: 'a',
        type: StudyType.card,
        title: 'Notes',
        action: StudyAction.notes,
        widthPercent: 72,
        minHeight: 200,
      );
      const directions = [
        Offset(-1, -1),
        Offset(0, -1),
        Offset(1, -1),
        Offset(-1, 0),
        Offset(1, 0),
        Offset(-1, 1),
        Offset(0, 1),
        Offset(1, 1),
      ];
      final edits = <StudyBlock>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Center(
                child: SizedBox(
                  width: 380,
                  child: StudyLayoutView(
                    blocks: const [card],
                    onMove: (_, __) {},
                    onSelect: (_) {},
                    onSize: edits.add,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      for (final (i, d) in directions.indexed) {
        await tester.drag(find.byKey(ValueKey('size-a-$i')), d * 65);
        await tester.pumpAndSettle();
        expect(edits.length, i + 1);
        expect(
          edits.last.widthPercent,
          d.dx == 0 ? equals(72) : greaterThan(72),
        );
        expect(
          edits.last.minHeight,
          d.dy == 0 ? equals(200) : greaterThan(200),
        );
        expect(
          StudyBlock.parse([edits.last.toJson()]).single.minHeight,
          edits.last.minHeight,
        );
      }
    },
  );
  testWidgets('live pill presents the timer and disappears after expiry', (
    tester,
  ) async {
    final at = DateTime.now().add(const Duration(minutes: 10));
    Widget show(DateTime due) => MaterialApp(
      home: Scaffold(body: Center(child: EventCountdown(due))),
    );
    await tester.pumpWidget(show(at));
    expect(find.byType(CoachPose), findsOneWidget);
    expect(
      tester.widget<LivePill>(find.byType(LivePill)).seconds,
      inInclusiveRange(598, 600),
    );
    await tester.pumpWidget(show(at.subtract(const Duration(hours: 1))));
    expect(find.byType(LivePill), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
    'Home editor positions text and publishes a renderable image after confirmation',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = _Repository();
      const url = 'https://example.test/cover.jpg';
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.teal, BlendMode.src);
      final picture = recorder.endRecording();
      final img = picture.toImageSync(400, 260);
      picture.dispose();
      final key = await ResizeImage(
        const NetworkImage(url),
        width: 1440,
      ).obtainKey(ImageConfiguration.empty);
      PaintingBinding.instance.imageCache.putIfAbsent(
        key,
        () => OneFrameImageStreamCompleter(Future.value(ImageInfo(image: img))),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isAdminProvider.overrideWithValue(true),
            adminRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: const PushCenter(onHome: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tester.enterText(find.byKey(const ValueKey('notice-source')), url);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('notice-input-0')),
        'Reading club',
      );
      await tester.enterText(
        find.byKey(const ValueKey('notice-input-1')),
        'Join in',
      );
      await tester.pumpAndSettle();
      await tap(find.text('16:9'));
      final heading = find.byKey(const ValueKey('caption-0'));
      expect(
        tester.widget<NoticeCanvas>(find.byType(NoticeCanvas)).title,
        'Reading club',
      );
      await tester.ensureVisible(heading);
      await tester.pumpAndSettle();
      await tester.drag(heading, const Offset(-55, -42));
      await tester.pumpAndSettle();
      await tap(heading);
      await tester.enterText(find.byType(TextFormField), 'Study club');
      await tap(find.text('Apply'));
      await tap(find.text('Every launch'));
      await tap(find.text('Publish'));
      expect(repo.notice, isNull);
      await tap(find.text('Publish').last);
      final data = repo.notice!;
      expect(data['canvas']['ratio'], '16:9');
      expect(data['canvas']['x0'], lessThan(.5));
      expect(data['repeat'], 'session');
      expect(data['title'], 'Study club');
      await tester.pumpWidget(
        MaterialApp(
          home: ImageNotice(
            url: url,
            description: 'Announcement',
            title: data['title'],
            subtitle: data['body'],
            design: data['canvas'],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NoticeCanvas), findsOneWidget);
      expect(find.text('Study club'), findsOneWidget);
      expect(find.text('Join in'), findsOneWidget);
    },
  );
}
