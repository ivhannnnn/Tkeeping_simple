import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// One worksheet: its name and its cells, row by row. A cell is a String,
/// a num, a DateTime (cells formatted as a date or time), or null.
class SheetData {
  final String name;
  final List<List<Object?>> rows;
  const SheetData(this.name, this.rows);
}

/// Reads the values of every sheet in an Excel .xlsx file (no formulas or
/// formatting, just what the cells show).
List<SheetData> readXlsx(Uint8List bytes) {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const FormatException(
      'This is not an .xlsx file. Open it in Excel and save it as .xlsx or .csv.',
    );
  }
  XmlDocument? xml(String path) {
    final f = zip.findFile(path);
    if (f == null) return null;
    return XmlDocument.parse(utf8.decode(f.content, allowMalformed: true));
  }

  Iterable<XmlElement> all(XmlNode n, String local) =>
      n.findAllElements(local, namespaceUri: '*');
  String? attr(XmlElement e, String local) {
    for (final a in e.attributes) {
      if (a.name.local == local) return a.value;
    }
    return null;
  }

  final workbook = xml('xl/workbook.xml');
  if (workbook == null) {
    throw const FormatException('This .xlsx file has no sheets.');
  }

  // Shared strings: most text cells point into this list.
  final shared = <String>[];
  final ss = xml('xl/sharedStrings.xml');
  if (ss != null) {
    for (final si in all(ss, 'si')) {
      final b = StringBuffer();
      for (final t in all(si, 't')) {
        // Skip phonetic hints (<rPh>), keep the visible text.
        if (t.parentElement?.name.local == 'rPh') continue;
        b.write(t.innerText);
      }
      shared.add(b.toString());
    }
  }

  // Which cell styles are dates or times.
  final dateStyles = <int>{};
  final styles = xml('xl/styles.xml');
  if (styles != null) {
    final custom = <int, String>{};
    for (final f in all(styles, 'numFmt')) {
      final id = int.tryParse(attr(f, 'numFmtId') ?? '');
      if (id != null) custom[id] = attr(f, 'formatCode') ?? '';
    }
    final xfs = all(styles, 'cellXfs').firstOrNull;
    if (xfs != null) {
      var i = 0;
      for (final xf in xfs.childElements.where((e) => e.name.local == 'xf')) {
        final id = int.tryParse(attr(xf, 'numFmtId') ?? '') ?? 0;
        if (_isDateFormat(id, custom[id])) dateStyles.add(i);
        i++;
      }
    }
  }

  // Sheet name → file, through the workbook's relationships.
  final targets = <String, String>{};
  final rels = xml('xl/_rels/workbook.xml.rels');
  if (rels != null) {
    for (final r in all(rels, 'Relationship')) {
      final id = attr(r, 'Id'), target = attr(r, 'Target');
      if (id == null || target == null) continue;
      targets[id] = target.startsWith('/')
          ? target.substring(1)
          : 'xl/${target.replaceFirst(RegExp(r'^\./'), '')}';
    }
  }

  final sheets = <SheetData>[];
  var n = 0;
  for (final s in all(workbook, 'sheet')) {
    n++;
    final name = attr(s, 'name') ?? 'Sheet $n';
    final path = targets[attr(s, 'id')] ?? 'xl/worksheets/sheet$n.xml';
    final doc = xml(path);
    if (doc == null) continue;
    sheets.add(SheetData(name, _readSheet(doc, shared, dateStyles, attr)));
  }
  return sheets;
}

List<List<Object?>> _readSheet(
  XmlDocument doc,
  List<String> shared,
  Set<int> dateStyles,
  String? Function(XmlElement, String) attr,
) {
  final rows = <List<Object?>>[];
  var nextRow = 1;
  for (final row in doc.findAllElements('row', namespaceUri: '*')) {
    final r = int.tryParse(attr(row, 'r') ?? '') ?? nextRow;
    nextRow = r + 1;
    while (rows.length < r - 1) {
      rows.add(<Object?>[]);
    }
    final cells = <Object?>[];
    var nextCol = 0;
    for (final c in row.childElements.where((e) => e.name.local == 'c')) {
      final ref = attr(c, 'r');
      final col = ref == null ? nextCol : _colIndex(ref);
      nextCol = col + 1;
      while (cells.length < col) {
        cells.add(null);
      }
      cells.add(_value(c, shared, dateStyles, attr));
    }
    rows.add(cells);
  }
  return rows;
}

Object? _value(
  XmlElement c,
  List<String> shared,
  Set<int> dateStyles,
  String? Function(XmlElement, String) attr,
) {
  String? v() =>
      c.childElements.where((e) => e.name.local == 'v').firstOrNull?.innerText;
  switch (attr(c, 't')) {
    case 's':
      final i = int.tryParse(v() ?? '');
      return i != null && i < shared.length ? shared[i] : null;
    case 'inlineStr':
      return c
          .findAllElements('t', namespaceUri: '*')
          .map((t) => t.innerText)
          .join();
    case 'str':
      return v();
    case 'b':
      return v() == '1' ? 'TRUE' : 'FALSE';
    case 'e':
      return null;
    case 'd': // ISO date stored as text
      return DateTime.tryParse(v() ?? '') ?? v();
  }
  final num? x = num.tryParse(v() ?? '');
  if (x == null) return null;
  final style = int.tryParse(attr(c, 's') ?? '');
  if (style != null && dateStyles.contains(style)) return excelSerial(x);
  return x;
}

/// Excel's day number (days since 30 Dec 1899, fraction = time of day) as a
/// local DateTime.
DateTime excelSerial(num x) {
  final days = x.floor();
  final ms = ((x - days) * 86400000).round();
  return DateTime(1899, 12, 30 + days, 0, 0, 0, ms);
}

int _colIndex(String ref) {
  var n = 0;
  for (final ch in ref.toUpperCase().codeUnits) {
    if (ch < 65 || ch > 90) break;
    n = n * 26 + (ch - 64);
  }
  return n - 1;
}

bool _isDateFormat(int id, String? code) {
  if ((id >= 14 && id <= 22) ||
      (id >= 27 && id <= 36) ||
      (id >= 45 && id <= 47) ||
      (id >= 50 && id <= 58)) {
    return true;
  }
  if (code == null) return false;
  final c = code
      .replaceAll(RegExp(r'"[^"]*"'), '')
      .replaceAll(RegExp(r'\[[^\]]*\]'), '')
      .replaceAll(RegExp(r'\\.'), '')
      .toLowerCase();
  return RegExp(r'[dmyhs]').hasMatch(c) && !c.contains('general');
}
