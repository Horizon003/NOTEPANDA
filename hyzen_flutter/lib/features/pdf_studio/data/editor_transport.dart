import 'dart:convert';
import 'dart:typed_data';

/// Reassemble a single, ordered WebView message. The length and offset are
/// UTF-16 code units in both JavaScript and Dart. No partial file ever reaches
/// the repository. A new transfer also discards an abandoned message.
final class EditorTransport {
  static const maxFrame = 96 * 1024;
  static const maxMessage =
      336 * 1024 * 1024; // 250 MB as base64, plus envelope.
  static final _header = RegExp(
    r'^P1:([0-9]{1,15}):([0-9]{1,9}):([0-9]{1,9}):',
  );
  StringBuffer? _data;
  int? _id;
  int? _total;

  void reset() {
    _data = null;
    _id = null;
    _total = null;
  }

  String? receive(String frame) {
    const invalid = FormatException('Incomplete transfer. Please retry.');
    if (!frame.startsWith('P1:')) {
      reset();
      if (frame.length > maxFrame) throw invalid;
      return frame;
    }
    final header = _header.firstMatch(frame);
    if (header == null) {
      reset();
      throw invalid;
    }
    final id = int.parse(header[1]!);
    final start = int.parse(header[2]!);
    final total = int.parse(header[3]!);
    if (start == 0) {
      _data = StringBuffer();
      _id = id;
      _total = total;
    }
    final count = frame.length - header.end;
    if (_id != id ||
        _total != total ||
        _data?.length != start ||
        count <= 0 ||
        count > maxFrame ||
        start + count > total ||
        total > maxMessage) {
      reset();
      throw invalid;
    }
    _data!.write(frame.substring(header.end));
    if (_data!.length != total) return null;
    final complete = _data!.toString();
    reset();
    return complete;
  }
}

Map<String, dynamic> decodeEditorMessage(String raw) {
  final message = jsonDecode(raw);
  if (message is! Map<String, dynamic> ||
      message['id'] is! int ||
      message['type'] is! String) {
    throw const FormatException('Invalid editor message.');
  }
  return message;
}

typedef ProjectSnapshot = ({String content, String kind, int pages});

/// Check the entire snapshot before committing. Run on a worker isolate when
/// images are present so that large files do not block Flutter's UI thread.
Uint8List encodeProjectSnapshot(ProjectSnapshot snapshot) {
  const invalid = FormatException('Invalid project. Previous save kept.');
  final data = utf8.encode(snapshot.content);
  if (data.length > 64 * 1024 * 1024) {
    throw const FormatException('Project exceeds 64 MB. Use smaller images.');
  }
  final model = jsonDecode(snapshot.content);
  if (model is! Map ||
      model['version'] != 1 ||
      model['kind'] != snapshot.kind ||
      model['assets'] is! Map ||
      snapshot.pages < 1) {
    throw invalid;
  }
  switch (snapshot.kind) {
    case 'word':
      final doc = model['doc'];
      if (doc is! Map ||
          doc['type'] != 'doc' ||
          doc['content'] is! List ||
          (doc['content'] as List).isEmpty ||
          model['page'] is! Map ||
          model['objects'] is! List) {
        throw invalid;
      }
    case 'slides':
      final slides = model['slides'];
      if (slides is! List ||
          slides.length != snapshot.pages ||
          slides.any((slide) => slide is! Map || slide['objects'] is! List)) {
        throw invalid;
      }
    default:
      throw invalid;
  }
  return data;
}
