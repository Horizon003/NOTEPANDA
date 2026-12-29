import 'dart:convert';
import 'dart:typed_data';
import '../admin/domain/import_csv.dart';
import '../admin/domain/import_formats.dart';

typedef Manifest = Map<String, dynamic>;
const prettyManifest = JsonEncoder.withIndent('  ');
const chapterColumns = [
  'partner',
  'year',
  'subject',
  'book',
  'author',
  'edition',
  'number',
  'chapter',
  'driveFileId',
  'startPage',
  'endPage',
  'topics',
];
const exampleRow = [
  'Example partner',
  '1',
  'Example subject',
  'Example book',
  '',
  '',
  '1',
  'Introduction',
  '',
  '1',
  '8',
  '',
];

Manifest collaborationDocument(String partner, List<Manifest> books) => {
  'format': 'notepanda-import',
  'version': '1.0',
  'type': 'collaboration',
  'collaboration': {'name': partner, 'books': books},
  'warnings': <String>[],
};

String? chapterId(String value) {
  final input = value.trim();
  if (input.isEmpty) return null;
  final uri = Uri.tryParse(input);
  final isUrl =
      uri != null &&
      uri.scheme == 'https' &&
      uri.host == 'drive.google.com' &&
      uri.userInfo.isEmpty &&
      !uri.hasPort &&
      (RegExp(
            r'^/file/d/[A-Za-z0-9_-]+(?:/view|/preview)?/?$',
          ).hasMatch(uri.path) ||
          (['/open', '/uc'].contains(uri.path) &&
              uri.queryParametersAll['id']?.length == 1));
  final id = !isUrl
      ? input
      : uri.path.startsWith('/file/')
      ? (uri.queryParameters.containsKey('id') ? '' : uri.pathSegments[2])
      : uri.queryParameters['id']!;
  if (!RegExp(r'^[A-Za-z0-9_-]{10,128}$').hasMatch(id)) {
    throw const FormatException('Use a Drive file ID or a Drive file link.');
  }
  return id;
}

Manifest readChapterTable(List<List<String>> rows) {
  if (rows.length < 2 ||
      rows.length > 101 ||
      rows.first.length != chapterColumns.length ||
      rows.first.join('|') != chapterColumns.join('|')) {
    throw const FormatException(
      'Use the chapter template headers in order and include 1–100 chapter rows.',
    );
  }
  final groups = <String, Manifest>{};
  String? partner;
  for (var i = 1; i < rows.length; i++) {
    final row = rows[i].map((v) => v.trim()).toList();
    Never error(String reason) =>
        throw FormatException('Row ${i + 1}: $reason');
    if (row.length > chapterColumns.length || row.length < 8) {
      error('Check the number of columns.');
    }
    while (row.length < chapterColumns.length) {
      row.add('');
    }
    for (final index in [0, 1, 2, 3, 6, 7]) {
      if (row[index].isEmpty) error('Missing ${chapterColumns[index]}.');
    }
    int number(int index) =>
        int.tryParse(row[index]) ?? error('Invalid ${chapterColumns[index]}.');
    partner ??= row[0];
    if (partner != row[0]) error('Use one partner per import.');
    final key = jsonEncode([number(1), row[2], row[3], row[5]]);
    final book = groups.putIfAbsent(
      key,
      () => {
        'year': number(1),
        'subject': row[2],
        'title': row[3],
        'author': row[4].isEmpty ? null : row[4],
        'edition': row[5].isEmpty ? null : row[5],
        'chapters': <Manifest>[],
      },
    );
    if ((book['author'] ?? '') != row[4]) {
      error('Author differs for the same book.');
    }
    String? id;
    try {
      id = chapterId(row[8]);
    } on FormatException catch (e) {
      error(e.message);
    }
    (book['chapters'] as List).add({
      'number': number(6),
      'title': row[7],
      'driveFileId': id,
      'startPage': row[9].isEmpty ? null : number(9),
      'endPage': row[10].isEmpty ? null : number(10),
      'topics': row[11]
          .split('|')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList(),
    });
  }
  return collaborationDocument(partner!, groups.values.toList());
}

Manifest readManifest(String input) {
  if (input.length > 131072 || utf8.encode(input).length > 131072) {
    throw const FormatException('Use a manifest under 128 KiB.');
  }
  // Reject excessive nesting before the JSON decoder or formatter traverses it.
  var depth = 0, quoted = false, escaped = false;
  for (final unit in input.codeUnits) {
    if (escaped) {
      escaped = false;
      continue;
    }
    if (quoted && unit == 92) {
      escaped = true;
      continue;
    }
    if (unit == 34) {
      quoted = !quoted;
      continue;
    }
    if (quoted) continue;
    if (unit == 91 || unit == 123) depth++;
    if (unit == 93 || unit == 125) depth--;
    if (depth > 10) {
      throw const FormatException('The JSON is nested too deeply.');
    }
  }
  final data = jsonDecode(input);
  if (data is! Manifest) {
    throw const FormatException('Expected one JSON object.');
  }
  return data;
}

String decodeImport(({String name, Uint8List bytes}) file) {
  if (file.bytes.length > 2 * 1024 * 1024) {
    throw const FormatException('Choose a chapter template under 2 MB.');
  }
  final ext = file.name.toLowerCase().split('.').last;
  if (ext == 'json') {
    return prettyManifest.convert(readManifest(utf8.decode(file.bytes)));
  }
  if (!['xlsx', 'csv', 'tsv'].contains(ext)) {
    throw const FormatException('Choose JSON, CSV, TSV or XLSX.');
  }
  final text = ext == 'xlsx'
      ? dataFileCsv(file.name, file.bytes)
      : utf8.decode(file.bytes);
  return prettyManifest.convert(readChapterTable(parseCsv(text)));
}

String buildImportPrompt({
  required String partner,
  required int year,
  required String subject,
  required String department,
  required String metadata,
  required Manifest schema,
}) {
  final reviewed = metadata.trim();
  final values = [partner, subject, department, reviewed].join(' ');
  if (RegExp(
    r'@|https?://|bearer\s|private.key|api[_-]?key|access[_-]?token|refresh[_-]?token|client[_-]?secret|eyJ[a-zA-Z0-9_-]{10,}\.',
    caseSensitive: false,
  ).hasMatch(values)) {
    throw const FormatException(
      'Remove personal information, links or credentials before copying. Use approved IDs only.',
    );
  }
  return '''Act as a structured academic content organizer for NotePanda.

Your task is to convert the supplied academic metadata, authorized Google Drive file references, folder structures and book information into valid NotePanda import JSON.

Import category: Collaboration
Collaboration: $partner
Professional year: $year
Department: ${department.trim().isEmpty ? 'Unspecified' : department}
Subject: $subject
Template: Collaboration chapter list
Schema version: ${schema['properties']['version']['const']}

Available source metadata:
$reviewed

Required JSON schema:
${jsonEncode(schema)}

Instructions:
1. Use only supplied source information.
2. Do not invent file IDs or Drive URLs.
3. Do not invent subjects, chapters or books.
4. Preserve the original academic hierarchy.
5. Maintain natural numerical order.
6. Organize professional years correctly.
7. Separate books, notes and other categories.
8. Identify cover images only when supported by metadata.
9. Preserve original file references.
10. Use null for missing optional information where allowed.
11. Mark uncertain information for administrator review.
12. Do not include private credentials.
13. Do not include executable code.
14. Do not include unnecessary personal information.
15. Follow the supplied schema exactly.
16. Use valid JSON double quotes.
17. Do not use trailing commas.
18. Do not include Markdown code fences.
19. Do not add explanatory text outside the JSON.
20. Return only one valid JSON object.

If essential information is missing, request clarification before generating the final JSON.''';
}
