import 'dart:typed_data';

Future<T> withGeneratedFile<T>(
  Uint8List data,
  String extension,
  Future<T> Function(String) consume,
) => Future.error(UnsupportedError('Creating files requires Android.'));

Future<void> replaceProjectFile(String target, Uint8List data) =>
    Future.error(UnsupportedError('Project storage requires Android.'));

Future<void> releaseWriterOutput(String path) async {}
