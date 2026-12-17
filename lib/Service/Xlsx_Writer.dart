import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Writes a one-sheet .xlsx file. The first row is the keys of the first map (the column headers);
/// numbers stay numbers, everything else is text (so nothing can run as a formula).
Uint8List buildXlsx(String sheetName, List<Map<String, dynamic>> rows) {
  String esc(String v) => const HtmlEscape(HtmlEscapeMode.element)
      .convert(v.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), ''));

  String column(int i) => i < 26 ? String.fromCharCode(65 + i) : column(i ~/ 26 - 1) + column(i % 26);

  final headers = rows.isEmpty ? <String>[] : rows.first.keys.toList();
  final table = <List<dynamic>>[headers, for (final r in rows) [for (final h in headers) r[h]]];

  final data = StringBuffer();
  for (var y = 0; y < table.length; y++) {
    data.write('<row r="${y + 1}">');
    for (var x = 0; x < table[y].length; x++) {
      final v = table[y][x];
      final ref = '${column(x)}${y + 1}';
      if (v is num && v.isFinite) {
        data.write('<c r="$ref"><v>$v</v></c>');
      } else if (v != null && '$v'.isNotEmpty) {
        data.write('<c r="$ref" t="inlineStr"><is><t xml:space="preserve">${esc('$v')}</t></is></c>');
      }
    }
    data.write('</row>');
  }

  const xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  const rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  final name = esc(sheetName.length > 31 ? sheetName.substring(0, 31) : sheetName).replaceAll('"', '');
  final files = {
    '[Content_Types].xml': '$xml<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
        '</Types>',
    '_rels/.rels': '$xml<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="$rel/officeDocument" Target="xl/workbook.xml"/></Relationships>',
    'xl/workbook.xml': '$xml<workbook xmlns="$main" xmlns:r="$rel">'
        '<sheets><sheet name="$name" sheetId="1" r:id="rId1"/></sheets></workbook>',
    'xl/_rels/workbook.xml.rels': '$xml<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="$rel/worksheet" Target="worksheets/sheet1.xml"/></Relationships>',
    'xl/worksheets/sheet1.xml': '$xml<worksheet xmlns="$main"><sheetData>$data</sheetData></worksheet>',
  };

  final zip = Archive();
  files.forEach((path, content) {
    final bytes = utf8.encode(content);
    zip.addFile(ArchiveFile(path, bytes.length, bytes));
  });
  return Uint8List.fromList(ZipEncoder().encode(zip));
}
