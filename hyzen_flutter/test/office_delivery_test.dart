import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hyzen_pharmd/core/utils/media_upload.dart';
import 'package:hyzen_pharmd/features/pdf_studio/data/studio_mime.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const office = 'application/vnd.openxmlformats-officedocument';
  const formats = {
    'PDF': 'application/pdf',
    'DOCX': '$office.wordprocessingml.document',
    'PPTX': '$office.presentationml.presentation',
    'doc': 'application/msword',
    'ppt': 'application/vnd.ms-powerpoint',
  };
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final format in formats.entries) {
    test(
      'device save and share send identical ${format.key} metadata',
      () async {
        final requests = <MethodCall>[];
        messenger.setMockMethodCallHandler(MediaUpload.channel, (call) async {
          requests.add(call);
          return true;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(MediaUpload.channel, null),
        );
        final name = 'نوٹس ${'Clinical review ' * 8}2.${format.key}';
        final path = '/workspace/documents/42.${format.key}';
        final mime = studioMime(path);
        await MediaUpload.exportDocument(path, name, mime);
        await MediaUpload.shareDocument(path, name, mime);
        expect(requests.map((call) => call.method), [
          'exportFile',
          'shareFile',
        ]);
        for (final call in requests) {
          expect(call.arguments, {
            'name': name,
            'path': path,
            'mime': format.value,
          });
        }
      },
    );
  }
}
