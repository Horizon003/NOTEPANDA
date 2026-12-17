// Exercise Flutter's actual WebView controller, channel dispatcher, validation,
// project storage and navigation. Stand in only for the native WebView/OS.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:hyzen_pharmd/app/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hyzen_pharmd/core/storage/local_store.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/pdf_studio_repository.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/studio_file_item.dart';
import 'package:hyzen_pharmd/features/pdf_studio/presentation/project_editor_screen.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

class _WebPlatform extends WebViewPlatform {
  late _WebController web;
  late _Navigation delegate;
  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) => web = _WebController(params);
  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => delegate = _Navigation(params);
  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => _PlatformView(params);
}

class _PlatformView extends PlatformWebViewWidget {
  _PlatformView(super.params) : super.implementation();
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class _Navigation extends PlatformNavigationDelegate {
  _Navigation(super.params) : super.implementation();
  late NavigationRequestCallback request;
  late WebResourceErrorCallback error;
  @override
  Future<void> setOnNavigationRequest(
    NavigationRequestCallback callback,
  ) async {
    request = callback;
  }

  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback callback) async {
    error = callback;
  }
}

typedef _Reply = Map<String, dynamic>;

class _WebController extends PlatformWebViewController {
  _WebController(super.params) : super.implementation();
  late JavaScriptChannelParams channel;
  late String asset;
  final commands = <String>[];
  final _pending = <int, Completer<_Reply>>{};
  StringBuffer? chunks;
  int sequence = 0;
  int frames = 0;
  @override
  Future<void> setJavaScriptMode(JavaScriptMode mode) async {
    expect(mode, JavaScriptMode.unrestricted);
  }

  @override
  Future<void> enableZoom(bool enabled) async => expect(enabled, false);
  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate handler,
  ) async {}
  @override
  Future<void> loadFlutterAsset(String key) async => asset = key;
  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams params) async {
    channel = params;
  }

  @override
  Future<void> runJavaScript(String script) async {
    if (script.startsWith('window.pandaReceive(')) {
      reply(script.substring('window.pandaReceive('.length, script.length - 1));
    } else if (script.startsWith('window.pandaChunk(')) {
      final parts = script
          .substring('window.pandaChunk('.length, script.length - 1)
          .split(',');
      if (parts.last == 'true') chunks = StringBuffer();
      frames++;
      chunks!.write(parts.first.replaceAll("'", ''));
      if (parts[1] == 'true') {
        reply(utf8.decode(base64Decode(chunks.toString())));
      }
    } else {
      commands.add(script);
    }
  }

  void reply(String raw) {
    final value = jsonDecode(raw) as _Reply;
    _pending.remove(value['id'])!.complete(value);
  }

  void send(String raw) =>
      channel.onMessageReceived(JavaScriptMessage(message: raw));

  Future<_Reply> call(String type, [Map<String, Object> fields = const {}]) {
    final id = ++sequence;
    final waiting = _pending[id] = Completer<_Reply>();
    final raw = jsonEncode({'id': id, 'type': type, ...fields});
    const step = 64 * 1024;
    if (raw.length <= step) {
      send(raw);
    } else {
      for (var start = 0; start < raw.length;) {
        var end = (start + step).clamp(0, raw.length);
        if (raw.codeUnitAt(end - 1) >> 10 == 0x36) end--;
        send('P1:$id:$start:${raw.length}:${raw.substring(start, end)}');
        start = end;
      }
    }
    return waiting.future.timeout(const Duration(seconds: 10));
  }
}

String _word(String text) => jsonEncode({
  'version': 1,
  'kind': 'word',
  'page': {'size': 'A4'},
  'doc': {
    'type': 'doc',
    'content': [
      {
        'type': 'paragraph',
        'content': [
          {'type': 'text', 'text': text},
        ],
      },
    ],
  },
  'objects': [],
  'assets': {},
});
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  const pdf = MethodChannel('com.hyzen.pharmd/pdf_studio');
  late Directory folder;
  late _WebPlatform platform;
  late ProviderContainer providers;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('panda-editor-');
    messenger.setMockMethodCallHandler(paths, (call) async => folder.path);
    Hive.init(folder.path);
    await Hive.openBox<String>(Boxes.pdfStudioHistory);
    WebViewPlatform.instance = platform = _WebPlatform();
    SharedPreferences.setMockInitialValues({});
    providers = ProviderContainer(
      overrides: [
        sharedPrefsProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
        authStateProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );
  });
  tearDown(() async {
    providers.dispose();
    messenger.setMockMethodCallHandler(paths, null);
    messenger.setMockMethodCallHandler(pdf, null);
    await Hive.close();
    await folder.delete(recursive: true);
  });

  Widget host({
    StudioFileItem? project,
    bool slides = false,
    bool dark = false,
  }) => UncontrolledProviderScope(
    container: providers,
    child: MaterialApp(
      theme: dark ? ThemeData.dark() : ThemeData.light(),
      themeAnimationDuration: Duration.zero,
      home: ProjectEditorScreen(slides: slides, project: project),
    ),
  );
  List<StudioFileItem> files() => providers.read(pdfStudioHistoryProvider);

  testWidgets('duplicate exit messages dismiss only the active editor', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: providers,
        child: MaterialApp(navigatorKey: navigator, home: const Text('Home')),
      ),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Workspace')),
      ),
    );
    await tester.pumpAndSettle();
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const ProjectEditorScreen(slides: false),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    final web = platform.web;
    final ready = web.call('ready');
    await tester.pump();
    expect((await ready)['error'], isNull);
    await tester.pumpAndSettle();
    for (var id = 2; id <= 4; id++) {
      web.send(jsonEncode({'id': id, 'type': 'exit'}));
    }
    await tester.pumpAndSettle();
    expect(find.text('Workspace'), findsOneWidget);
    expect(find.text('Home'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A missing local script has a bounded wait and a way back', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 16));
    expect(find.textContaining('Android System WebView'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(files(), isEmpty);
  });

  testWidgets(
    'Only the editor asset can navigate, and Android appearance and pause reach it',
    (tester) async {
      await tester.pumpWidget(host(slides: true));
      final web = platform.web;
      expect(web.asset, 'assets/editor/index.html');
      expect(web.channel.name, 'PandaBridge');
      final request = platform.delegate.request;
      for (final url in [
        'https://example.org',
        'file:///sdcard/other.html',
        'data:text/html,test',
        'about:blank',
      ]) {
        expect(
          await request(NavigationRequest(url: url, isMainFrame: true)),
          NavigationDecision.prevent,
        );
      }
      expect(
        await request(
          NavigationRequest(
            url: 'file:///android_asset/flutter_assets/${web.asset}',
            isMainFrame: true,
          ),
        ),
        NavigationDecision.navigate,
      );
      var response = web.call('ready');
      await tester.pump();
      final ready = (await response)['result'];
      expect(ready['kind'], 'slides');
      expect(ready['dark'], isFalse);
      await tester.pumpWidget(host(slides: true, dark: true));
      await tester.pump();
      expect(web.commands.last, contains('"dark":true'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(web.commands.last, contains('pandaPause'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(files(), isEmpty);
    },
  );

  testWidgets(
    'Real Workspace save, rename, rejected output and chunked reopen preserve the last revision',
    (tester) async {
      await tester.pumpWidget(host());
      final web = platform.web;
      final revision = _word('Lahore • اردو 🐼 ' * 11000);
      await tester.runAsync(() async {
        final first = await web.call('ready');
        expect(first['result']['data'], isNull);
        final save = await web.call('save', {
          'title': 'Lecture',
          'pages': 1,
          'data': _word('First draft'),
        });
        expect(save['error'], isNull);
        expect(files().single.visibleTitle, 'Lecture');
        final previous = files().single.id;
        final update = await web.call('save', {
          'title': 'Notes',
          'pages': 2,
          'data': revision,
        });
        expect(update['error'], isNull);
        expect(files().single.id, previous);
        expect(files().single.pageCount, 2);
        final invalid = await web.call('save', {
          'title': 'Corrupt',
          'pages': 2,
          'data': '{}',
        });
        expect(invalid['error'], isNotNull);
        expect(files().single.visibleTitle, 'Notes');
        expect(
          await File(files().single.internalFilePath).readAsString(),
          revision,
        );
        final wrong = await web.call('export', {
          'extension': 'pptx',
          'name': 'Bad',
          'data': 'AA==',
          'pages': 2,
        });
        expect(wrong['error'], isNotNull);
        expect(files(), hasLength(1));
      });
      await tester.pumpWidget(const SizedBox());
      final original = files().single;
      await tester.pumpWidget(host(project: original));
      final reopened = platform.web;
      expect(reopened, isNot(same(web)));
      await tester.runAsync(() async {
        final opened = await reopened.call('ready');
        expect(opened['result']['title'], 'Notes');
        expect(opened['result']['data'], revision);
        expect(reopened.frames, greaterThan(1));
      });
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
  for (final slides in [false, true]) {
    final title = slides ? 'startup' : 'report';
    final extension = slides ? 'pptx' : 'docx';
    testWidgets(
      'The $extension export and thumbnail persist, invalid PDFs are removed',
      (tester) async {
        await tester.pumpWidget(host(slides: slides));
        final web = platform.web;
        final pages = slides ? 10 : 1;
        var actual = pages + 1;
        messenger.setMockMethodCallHandler(pdf, (call) async {
          expect(call.method, 'pageCount');
          return actual;
        });
        await tester.runAsync(() async {
          await web.call('ready');
          final source = File('qa/workspace/exports/$title.$extension');
          final preview = await File(
            'qa/workspace/exports/$title-preview.png',
          ).readAsBytes();
          final bytes = await source.readAsBytes();
          final res = await web.call('export', {
            'name': 'Example',
            'extension': extension,
            'data': base64Encode(bytes),
            'preview': base64Encode(preview),
            'pages': pages,
          });
          expect(res['error'], isNull);
          final office = files().single;
          expect(office.pageCount, pages);
          expect(office.displayName, 'Example.$extension');
          expect(
            await File(office.internalFilePath).readAsBytes(),
            orderedEquals(bytes),
          );
          expect(
            await File(office.thumbnailPath!).readAsBytes(),
            orderedEquals(preview),
          );
          final binary = await File(
            'qa/workspace/exports/$title.pdf',
          ).readAsBytes();
          final payload = {
            'name': 'Example',
            'extension': 'pdf',
            'data': base64Encode(binary),
            'pages': pages,
          };
          final invalid = await web.call('export', payload);
          expect(invalid['error'], isNotNull);
          expect(files().single.id, office.id);
          actual = pages;
          final ok = await web.call('export', payload);
          expect(ok['error'], isNull);
          expect(files(), hasLength(2));
          final saved = files().firstWhere((f) => f.id != office.id);
          expect(
            await File(saved.internalFilePath).readAsBytes(),
            orderedEquals(binary),
          );
        });
        await tester.pump();
      },
    );
  }
}
