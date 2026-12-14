// Convert real exports into temporary project snapshots for browser tests.
import 'dart:io';
import 'package:hyzen_pharmd/features/pdf_studio/data/office_import.dart';

void main(List<String> paths) {
  for (final path in paths) {
    final result = importOfficeCopy((
      bytes: File(path).readAsBytesSync(),
      slides: path.endsWith('.pptx'),
    ));
    File('$path.snapshot.json').writeAsBytesSync(result.data);
    stdout.writeln([path, result.pages, result.warnings, result.data.length]);
  }
}
