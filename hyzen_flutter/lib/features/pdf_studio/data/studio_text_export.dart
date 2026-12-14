import 'package:pdfrx/pdfrx.dart';

/// Preserve the page boundaries when exporting text. Numbering must not
/// make an image-only document look as though text extraction succeeded.
String studioTextPages(List<String> pages, {bool markdown = false}) {
  if (!pages.any((p) => p.trim().isNotEmpty)) return '';
  final buffer = StringBuffer();
  for (final (i, page) in pages.indexed) {
    if (markdown) {
      // Treat selectable text as content, never raw HTML or image links.
      final escaped = page
          .replaceAll('\r\n', '\n')
          .replaceAll('\r', '\n')
          .replaceAllMapped(
            RegExp(r'[\\\x60*_\[\]{}#<>!|~]'),
            (m) => '\\${m[0]}',
          )
          .replaceAllMapped(
            RegExp(r'^(\s*)([-+]|\d+[.)])(?=\s)', multiLine: true),
            (m) {
              final mark = m[2]!;
              return '${m[1]}${mark.substring(0, mark.length - 1)}\\${mark[mark.length - 1]}';
            },
          );
      if (i > 0) buffer.writeln();
      buffer.writeln('## Page ${i + 1}\n');
      buffer.writeln(escaped.trimRight().replaceAll('\n', '  \n'));
    } else {
      if (i > 0) buffer.writeln('\n\n--- Page ${i + 1} ---\n');
      buffer.write(page);
    }
  }
  return buffer.toString();
}

/// Extracts selectable PDF text. Image-only pages need OCR and return blank.
Future<String> extractStudioPdfText(
  String path, {
  bool markdown = false,
}) async {
  final document = await PdfDocument.openFile(path);
  try {
    final pages = <String>[];
    for (final page in document.pages) {
      pages.add((await page.loadText()).fullText);
    }
    return studioTextPages(pages, markdown: markdown);
  } finally {
    await document.dispose();
  }
}
