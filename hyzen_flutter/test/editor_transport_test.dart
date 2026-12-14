import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/editor_transport.dart';

void main() {
  test(
    'large multi-byte editor messages preserve every character in order',
    () {
      final transport = EditorTransport();
      final raw = jsonEncode({
        'id': 32,
        'type': 'save',
        'data': 'تحقیق 📘' * 29000,
      });
      final total = raw.length;
      const step = 31 * 1024;
      String? result;
      for (int offset = 0; offset < total; offset += step) {
        final part = raw.substring(offset, (offset + step).clamp(0, total));
        expect(result, isNull);
        result = transport.receive('P1:32:$offset:$total:$part');
      }
      expect(result, raw);
      expect(decodeEditorMessage(result!)['data'], 'تحقیق 📘' * 29000);
    },
  );
  test('out of order and oversized messages never become workspace files', () {
    final transport = EditorTransport();
    expect(transport.receive('P1:1:0:6:abc'), isNull);
    for (final frame in [
      'P1:1:4:6:ef',
      'P1:1:3:6:def',
      'P1:1:0:800000000:x',
      'P1:2:0:2:abc',
      'P1:1:bad',
    ]) {
      expect(() => transport.receive(frame), throwsFormatException);
    }
    expect(transport.receive('P1:4:0:6:abc'), isNull);
    expect(transport.receive('P1:5:0:2:ok'), 'ok');
    expect(transport.receive('P1:4:0:6:abc'), isNull);
    expect(transport.receive('{"id":9}'), '{"id":9}');
    expect(() => decodeEditorMessage('{}'), throwsFormatException);
    expect(() => decodeEditorMessage('[]'), throwsFormatException);
  });
  test('latest complete project required for autosave', () {
    final data = {
      'version': 1,
      'kind': 'word',
      'assets': {},
      'page': {},
      'objects': [],
      'doc': {
        'type': 'doc',
        'content': [
          {'type': 'paragraph'},
        ],
      },
    };
    final snapshot = (content: jsonEncode(data), kind: 'word', pages: 2);
    expect(utf8.decode(encodeProjectSnapshot(snapshot)), snapshot.content);
    expect(
      () => encodeProjectSnapshot((
        content: snapshot.content,
        kind: 'slides',
        pages: 2,
      )),
      throwsFormatException,
    );
    data['doc'] = {'type': 'doc', 'content': []};
    expect(
      () => encodeProjectSnapshot((
        content: jsonEncode(data),
        kind: 'word',
        pages: 1,
      )),
      throwsFormatException,
    );
    final deck = jsonEncode({
      'version': 1,
      'kind': 'slides',
      'assets': {},
      'slides': [
        {'objects': []},
      ],
    });
    expect(
      utf8.decode(
        encodeProjectSnapshot((content: deck, kind: 'slides', pages: 1)),
      ),
      deck,
    );
    expect(
      () => encodeProjectSnapshot((content: deck, kind: 'slides', pages: 2)),
      throwsFormatException,
    );
  });
}
