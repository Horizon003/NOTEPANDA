import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';
import 'import_formats.dart';

const importTemplateRows = <Map<String, String>>[
  {
    'Type': 'Notes',
    'Professional Year': '2nd Professional',
    'Semester': 'Semester 1',
    'Subject': 'Pharmacology',
    'Section': 'Notes',
    'Topic': 'ANS',
    'File Name': 'ANS notes.pdf',
    'Link': 'https://drive.google.com/file/d/REPLACE_WITH_FILE_ID/view',
    'published': 'true',
  },
  {
    'Type': 'Books',
    'Professional Year': '2nd Professional',
    'Semester': 'Semester 1',
    'Subject': 'Pharmacology',
    'Section': 'Books',
    'Topic': 'ANS',
    'File Name': 'ANS textbook.pdf',
    'Link': 'https://drive.google.com/file/d/REPLACE_WITH_FILE_ID/view',
    'published': 'true',
  },
  {
    'Type': 'Special Books',
    'Professional Year': '2nd Professional',
    'Semester': 'Semester 1',
    'Subject': 'Pharmacology',
    'Section': 'Guide Books',
    'Topic': 'ANS',
    'File Name': 'ANS guide.pdf',
    'Link': 'https://drive.google.com/file/d/REPLACE_WITH_FILE_ID/view',
    'published': 'true',
  },
  {
    'Type': 'MCQs',
    'Professional Year': '2nd Professional',
    'Semester': 'Semester 1',
    'Subject': 'Pharmacology',
    'Section': 'Practice',
    'Topic': 'ANS',
    'File Name': 'ANS MCQs.pdf',
    'Link': 'https://drive.google.com/file/d/REPLACE_WITH_FILE_ID/view',
    'published': 'true',
  },
  {
    'Type': 'Past Papers',
    'Professional Year': '2nd Professional',
    'Semester': 'Semester 1',
    'Subject': 'Pharmacology',
    'Section': 'Past Papers',
    'Topic': '2025',
    'File Name': 'Pharmacology past paper.pdf',
    'Link': 'https://drive.google.com/file/d/REPLACE_WITH_FILE_ID/view',
    'published': 'true',
  },
  {
    'Type': 'Lectures',
    'Professional Year': '2nd Professional',
    'Semester': 'Semester 1',
    'Subject': 'Pharmacology',
    'Section': '',
    'Topic': 'ANS',
    'File Name': '',
    'Link': 'https://www.youtube.com/watch?v=VIDEO_ID',
    'published': 'true',
  },
];
String importTemplateCsv() => tableCsv([
  importTemplateRows.first.keys.toList(),
  for (final r in importTemplateRows) r.values.toList(),
]);
String importTemplateJson() =>
    const JsonEncoder.withIndent('  ').convert(importTemplateRows);
Uint8List importTemplateXlsx({bool blank = false}) => _workbook(blank: blank);

Uint8List chapterTemplateXlsx(List<List<String>> table) =>
    _workbook(blank: true, chapterTable: table);

Uint8List _workbook({required bool blank, List<List<String>>? chapterTable}) {
  final zip = Archive();
  void put(String path, String text) {
    final bytes = utf8.encode(text);
    zip.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  final names = chapterTable != null
      ? const ["Chapters"]
      : blank
      ? const ["Resources"]
      : const [
          'Notes',
          'Special Books and Notes',
          'MCQs',
          'Past Papers',
          'Lectures',
        ];
  String esc(String s) => XmlText(s).toXmlString();
  put(
    '[Content_Types].xml',
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>${[for (var i = 1; i <= names.length; i++) '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'].join()}</Types>',
  );
  put(
    '_rels/.rels',
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>',
  );
  put(
    'xl/workbook.xml',
    '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>${[for (var i = 0; i < names.length; i++) '<sheet name="${names[i]}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}</sheets></workbook>',
  );
  put(
    'xl/_rels/workbook.xml.rels',
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">${[for (var i = 1; i <= names.length; i++) '<Relationship Id="rId$i" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet$i.xml"/>'].join()}</Relationships>',
  );
  for (var i = 0; i < names.length; i++) {
    final rows = importTemplateRows
        .where(
          (r) => switch (i) {
            0 => r['Type'] == 'Notes' || r['Type'] == 'Books',
            1 => r['Type'] == 'Special Books',
            2 => r['Type'] == 'MCQs',
            3 => r['Type'] == 'Past Papers',
            _ => r['Type'] == 'Lectures',
          },
        )
        .toList();
    final table =
        chapterTable ??
        [
          importTemplateRows.first.keys.toList(),
          if (!blank)
            for (final row in rows) row.values.toList(),
        ];
    put(
      'xl/worksheets/sheet${i + 1}.xml',
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" state="frozen"/></sheetView></sheetViews><cols><col min="1" max="6" width="23" customWidth="1"/><col min="7" max="8" width="45" customWidth="1"/><col min="9" max="9" width="14" customWidth="1"/></cols><sheetData>${[
        for (var y = 0; y < table.length; y++) '<row r="${y + 1}">${[for (var x = 0; x < table[y].length; x++) '<c r="${String.fromCharCode(65 + x)}${y + 1}" t="inlineStr"><is><t xml:space="preserve">${esc(table[y][x])}</t></is></c>'].join()}</row>',
      ].join()}</sheetData>${chapterTable == null ? '<autoFilter ref="A1:I1"/><dataValidations count="2"><dataValidation type="list" allowBlank="1" sqref="A2:A2001"><formula1>"Notes,Books,Slides,Special Books,MCQs,Past Papers,Lectures"</formula1></dataValidation><dataValidation type="list" allowBlank="1" sqref="I2:I2001"><formula1>"true,false"</formula1></dataValidation></dataValidations>' : '<autoFilter ref="A1:L1"/>'}</worksheet>',
    );
  }
  return Uint8List.fromList(ZipEncoder().encode(zip)!);
}

String get sheetHeader => importTemplateRows.first.keys.join('\t');
String get sheetPrompt =>
    '''Prepare a NotePanda import sheet from the files and links I supply.
Return a tab-separated table only. Use this exact header once:
$sheetHeader
One file per row. Use only real supplied links. Never guess IDs, invent links or use folder links. Use the individual HTTPS Drive share link, a direct HTTPS document link or a YouTube link for Lectures. Keep the original file extension and name. Type must be Notes, Books, Slides, Special Books, MCQs, Past Papers or Lectures. Keep years like 2nd Professional and semesters like Semester 1. Use the subject and topic from my folder structure. Use the resource type for Section unless I give a category. Use true for published unless marked draft (false). No formulas, markdown or extra commentary. Ask me first if the year, semester, subject or links are missing.''';
