import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:intl/intl.dart';

import 'models.dart';
import 'repo.dart';
import 'xlsx_reader.dart';

/// Reads an old DTR file into sheets of cells: Excel (.xlsx) or a text
/// table (.csv, .tsv, .txt; comma, semicolon or tab separated).
List<SheetData> readDtrFile(String fileName, Uint8List bytes) {
  final name = fileName.toLowerCase();
  if (name.endsWith('.xls')) {
    throw const FormatException(
      'Old .xls files can\'t be read. Open it in Excel (or Google Sheets) and save it as .xlsx or .csv.',
    );
  }
  final isZip = bytes.length > 3 && bytes[0] == 0x50 && bytes[1] == 0x4B;
  if (name.endsWith('.xlsx') || isZip) return readXlsx(bytes);

  var text = utf8.decode(bytes, allowMalformed: true);
  if (text.startsWith('﻿')) text = text.substring(1);
  final firstLine = text
      .split(RegExp(r'\r?\n'))
      .firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
  String delimiter = ',';
  var best = 0;
  for (final d in const [',', ';', '\t']) {
    final n = d.allMatches(firstLine).length;
    if (n > best) {
      best = n;
      delimiter = d;
    }
  }
  final rows = CsvDecoder(fieldDelimiter: delimiter).convert(text);
  return [
    SheetData(fileName, [
      for (final r in rows)
        [for (final c in r) c is String ? c : c?.toString()],
    ]),
  ];
}

/// One row of the file as read: who, which day, and the two times in
/// minutes after midnight.
class ParsedRow {
  final int line; // row number in the sheet (1 = first row)
  final String? who; // email or name, when the file has an intern column
  final DateTime? day;
  final int? inMin;
  final int? outMin;
  final String? error;
  const ParsedRow({
    required this.line,
    this.who,
    this.day,
    this.inMin,
    this.outMin,
    this.error,
  });
}

class ParseResult {
  final List<ParsedRow> rows;
  final bool hasWho;

  /// The file only gives day numbers (1–31); [month] says which month.
  final bool needsMonth;

  /// Month read from a title like "For the month of December 2026".
  final DateTime? monthGuess;

  /// Which columns were used, for showing the admin.
  final String columns;
  const ParseResult({
    required this.rows,
    required this.hasWho,
    required this.needsMonth,
    required this.monthGuess,
    required this.columns,
  });
}

enum _Kind { date, email, name, timeIn, timeOut }

class _Col {
  final int index;
  final _Kind kind;
  final bool pm; // an afternoon column (P.M. arrival / departure)
  final String label;
  const _Col(this.index, this.kind, this.pm, this.label);
}

String _norm(Object? v) => (v ?? '')
    .toString()
    .toLowerCase()
    .replaceAll('.', '')
    .replaceAll(RegExp(r'[^a-z0-9@]+'), ' ')
    .trim();

_Kind? _kindOf(String h) {
  if (h.isEmpty) return null;
  final w = h.split(' ').toSet();
  if (w.contains('email') || w.contains('e') && w.contains('mail')) {
    return _Kind.email;
  }
  if (w.contains('out') ||
      w.contains('timeout') ||
      w.contains('departure') ||
      w.contains('depart') ||
      w.contains('logout') ||
      w.contains('end')) {
    return _Kind.timeOut;
  }
  if (w.contains('in') ||
      w.contains('timein') ||
      w.contains('arrival') ||
      w.contains('arrive') ||
      w.contains('login') ||
      w.contains('start')) {
    return _Kind.timeIn;
  }
  if (w.contains('date') ||
      h == 'day' ||
      w.contains('petsa') ||
      w.contains('araw')) {
    return _Kind.date;
  }
  if (w.contains('name') ||
      w.contains('intern') ||
      w.contains('student') ||
      w.contains('trainee') ||
      w.contains('employee')) {
    return _Kind.name;
  }
  return null;
}

final _months = {
  for (final (i, m) in const [
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec',
  ].indexed)
    m: i + 1,
};

DateTime? _monthIn(String text) {
  final m = RegExp(
    r'\b(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?\s*,?\s*(\d{4})\b',
    caseSensitive: false,
  ).firstMatch(text);
  if (m == null) return null;
  return DateTime(int.parse(m[2]!), _months[m[1]!.toLowerCase()]!);
}

/// Finds the Date / Time In / Time Out (and optional intern) columns and
/// reads every row.
///
/// Columns are found by their headings (Date, Time In, Time Out, In, Out,
/// Arrival, Departure, A.M./P.M., Email, Name…). With two In and two Out
/// columns (the A.M. / P.M. DTR form), Time In is the first arrival and
/// Time Out the last departure; the app removes lunch itself.
ParseResult parseDtrRows(List<List<Object?>> rows, {DateTime? month}) {
  var headerAt = -1;
  var cols = <_Col>[];
  for (var r = 0; r < rows.length && r < 25; r++) {
    final prev = r > 0 ? rows[r - 1] : const <Object?>[];
    final found = <_Col>[];
    var carry = '';
    for (var c = 0; c < rows[r].length; c++) {
      final above = c < prev.length ? _norm(prev[c]) : '';
      if (above.isNotEmpty) carry = above;
      final h = _norm(rows[r][c]);
      final k = _kindOf(h);
      if (k == null) continue;
      final words = '$carry $h'.split(' ');
      final pm = words.contains('pm') || words.contains('afternoon');
      found.add(_Col(c, k, pm, rows[r][c].toString().trim()));
    }
    final hasTime = found.any(
      (c) => c.kind == _Kind.timeIn || c.kind == _Kind.timeOut,
    );
    var hasDate = found.any((c) => c.kind == _Kind.date);
    if (hasTime && !hasDate) {
      // Two-row heading: "Day" above, "Arrival / Departure" below.
      for (var c = 0; c < prev.length; c++) {
        if (_kindOf(_norm(prev[c])) == _Kind.date) {
          found.add(_Col(c, _Kind.date, false, prev[c].toString().trim()));
          hasDate = true;
          break;
        }
      }
    }
    if (hasTime && hasDate) {
      headerAt = r;
      cols = found;
      break;
    }
  }

  final noHeader = headerAt < 0;
  if (noHeader) {
    // No headings: assume Date, Time In, Time Out in the first columns.
    cols = const [
      _Col(0, _Kind.date, false, 'column A'),
      _Col(1, _Kind.timeIn, false, 'column B'),
      _Col(2, _Kind.timeOut, false, 'column C'),
    ];
  }

  DateTime? guess;
  for (var r = 0; r < (noHeader ? 0 : headerAt); r++) {
    guess ??= _monthIn(rows[r].whereType<Object>().join(' '));
  }
  final useMonth = month ?? guess;

  _Col? first(_Kind k) => cols.where((c) => c.kind == k).firstOrNull;
  final dateCol = first(_Kind.date)!;
  final emailCol = first(_Kind.email);
  final nameCol = first(_Kind.name);
  final ins = cols.where((c) => c.kind == _Kind.timeIn).toList();
  final outs = cols.where((c) => c.kind == _Kind.timeOut).toList();

  Object? cell(List<Object?> row, _Col? c) =>
      c != null && c.index < row.length ? row[c.index] : null;
  bool blank(Object? v) => v == null || v.toString().trim().isEmpty;

  var needsMonth = false;
  final out = <ParsedRow>[];
  for (var r = headerAt + 1; r < rows.length; r++) {
    final row = rows[r];
    final rawDate = cell(row, dateCol);
    final inVals = [for (final c in ins) (c, cell(row, c))];
    final outVals = [for (final c in outs) (c, cell(row, c))];
    final anyTime = [...inVals, ...outVals].any((e) => !blank(e.$2));
    if (!anyTime) continue; // blank, weekend, or a TOTAL line

    final who = [
      cell(row, emailCol),
      cell(row, nameCol),
    ].firstWhere((v) => !blank(v), orElse: () => null)?.toString().trim();

    final (day, bareDay) = _parseDate(rawDate, useMonth);
    if (bareDay) needsMonth = true;

    int? tin, tout;
    var outMarked = false; // Time Out written with AM / PM
    String? bad;
    for (final (c, v) in inVals) {
      if (blank(v)) continue;
      final t = _parseTime(v, pm: c.pm);
      if (t == null) {
        bad = 'Can\'t read the time "$v"';
      } else {
        tin ??= t;
      }
    }
    for (final (c, v) in outVals) {
      if (blank(v)) continue;
      final t = _parseTime(v, pm: c.pm);
      if (t == null) {
        bad = 'Can\'t read the time "$v"';
      } else {
        tout = t; // the last departure of the day
        outMarked =
            v is String &&
            RegExp(
              r'[ap]\.?\s*m?\.?\s*$',
              caseSensitive: false,
            ).hasMatch(v.trim());
      }
    }
    // "5:00" written without PM in a Time Out column.
    if (tin != null &&
        tout != null &&
        !outMarked &&
        tout <= tin &&
        tout < 12 * 60) {
      tout += 12 * 60;
    }

    String? error = bad;
    if (day == null) {
      error ??= bareDay
          ? 'Choose the month for this file'
          : blank(rawDate)
          ? 'No date'
          : 'Can\'t read the date "$rawDate"';
    } else if (tin == null) {
      error ??= 'No Time In';
    } else if (tout != null && tout <= tin) {
      error ??= 'Time Out is before Time In';
    }
    out.add(
      ParsedRow(
        line: r + 1,
        who: who,
        day: day,
        inMin: tin,
        outMin: tout,
        error: error,
      ),
    );
  }

  final used = [
    dateCol.label,
    ...ins.map((c) => c.label),
    ...outs.map((c) => c.label),
    if (emailCol != null) emailCol.label,
    if (nameCol != null && emailCol == null) nameCol.label,
  ];
  return ParseResult(
    rows: out,
    hasWho: emailCol != null || nameCol != null,
    needsMonth: needsMonth,
    monthGuess: guess,
    columns: noHeader
        ? 'No headings found: reading column A as Date, B as Time In, C as Time Out.'
        : 'Columns used: ${used.join(', ')}',
  );
}

/// (date, isBareDayNumber)
(DateTime?, bool) _parseDate(Object? v, DateTime? month) {
  if (v == null) return (null, false);
  if (v is DateTime) {
    if (v.year < 1901) return (null, false); // a time, not a date
    return (DateTime(v.year, v.month, v.day), false);
  }
  if (v is num) {
    if (v == v.roundToDouble() && v >= 1 && v <= 31) {
      return (month == null ? null : _dayOf(month, v.toInt()), true);
    }
    if (v > 20000 && v < 80000) {
      final d = excelSerial(v);
      return (DateTime(d.year, d.month, d.day), false);
    }
    return (null, false);
  }
  final s = v.toString().trim();
  if (s.isEmpty) return (null, false);
  final asNum = int.tryParse(s);
  if (asNum != null) return _parseDate(asNum, month);

  // 2026-12-01, 2026/12/01 (maybe with a time after it)
  var m = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})').firstMatch(s);
  if (m != null) {
    return (_ymd(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!)), false);
  }
  // 12/01/2026, 1/12/26 (month first, unless the first number is over 12)
  m = RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})').firstMatch(s);
  if (m != null) {
    var a = int.parse(m[1]!), b = int.parse(m[2]!);
    var y = int.parse(m[3]!);
    if (y < 100) y += 2000;
    if (a > 12) (a, b) = (b, a);
    return (_ymd(y, a, b), false);
  }
  // Dec 1, 2026 / December 1 2026 / Mon, Dec 1, 2026
  m = RegExp(
    r'(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?\s+(\d{1,2})(?:st|nd|rd|th)?,?\s+(\d{4})',
    caseSensitive: false,
  ).firstMatch(s);
  if (m != null) {
    return (
      _ymd(int.parse(m[3]!), _months[m[1]!.toLowerCase()]!, int.parse(m[2]!)),
      false,
    );
  }
  // 1 Dec 2026 / 01-Dec-2026
  m = RegExp(
    r'(\d{1,2})[\s-]+(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?[\s,-]+(\d{2,4})',
    caseSensitive: false,
  ).firstMatch(s);
  if (m != null) {
    var y = int.parse(m[3]!);
    if (y < 100) y += 2000;
    return (_ymd(y, _months[m[2]!.toLowerCase()]!, int.parse(m[1]!)), false);
  }
  return (null, false);
}

DateTime? _ymd(int y, int m, int d) {
  if (m < 1 || m > 12 || d < 1 || d > 31) return null;
  final t = DateTime(y, m, d);
  return t.month == m ? t : null; // rejects 31 Feb and the like
}

DateTime? _dayOf(DateTime month, int d) => _ymd(month.year, month.month, d);

/// Minutes after midnight, or null if unreadable. [pm]: an afternoon
/// column, so "1:00" means 1:00 PM.
int? _parseTime(Object? v, {bool pm = false}) {
  int fix(int h, int m) {
    if (pm && h >= 1 && h < 12) h += 12;
    return h * 60 + m;
  }

  if (v is DateTime) return v.hour * 60 + v.minute;
  if (v is num) {
    if (v >= 0 && v < 1) {
      final mins = (v * 24 * 60).round();
      return mins >= 24 * 60 ? null : mins;
    }
    if (v == v.roundToDouble() && v >= 1 && v < 24) return fix(v.toInt(), 0);
    return null;
  }
  final s = v.toString().trim().toLowerCase();
  final m = RegExp(
    r'(\d{1,2})(?:[:.](\d{2}))?(?::\d{2}(?:\.\d+)?)?\s*([ap])?\.?\s*m?\.?\s*$',
  ).firstMatch(s);
  if (m == null) {
    final n = num.tryParse(s);
    return n == null ? null : _parseTime(n, pm: pm);
  }
  var h = int.parse(m[1]!);
  final min = int.parse(m[2] ?? '0');
  if (m[2] == null && m[3] == null && s.length > 2) {
    return null; // a bare number that isn't an hour
  }
  if (h > 23 || min > 59) return null;
  final ap = m[3];
  if (ap != null) {
    if (h < 1 || h > 12) return null;
    if (ap == 'p' && h != 12) h += 12;
    if (ap == 'a' && h == 12) h = 0;
    return h * 60 + min;
  }
  return fix(h, min);
}

/// A row matched to an intern and checked against existing records.
class ImportItem {
  final ParsedRow row;
  final AppUser? intern;
  final DateTime? timeIn;
  final DateTime? timeOut;
  final String? problem;

  /// The intern already has a record that day; importing replaces it.
  final bool replaces;
  const ImportItem({
    required this.row,
    this.intern,
    this.timeIn,
    this.timeOut,
    this.problem,
    this.replaces = false,
  });

  bool get ok => problem == null;
  String get dateKey => Repo.todayKey(row.day!);
  String get docId => '${intern!.uid}_$dateKey';
}

String _nameKey(String s) {
  final words = _norm(s).split(' ').where((w) => w.isNotEmpty).toList()..sort();
  return words.join(' ');
}

/// Matches each row to an intern ([intern], or by the file's email / name
/// column), and refuses days that are today or later and days listed
/// twice. A day that already has a record is replaced when [replace] is
/// true, otherwise skipped.
List<ImportItem> planImport(
  ParseResult parsed, {
  required List<AppUser> interns,
  AppUser? intern,
  required List<DayRecord> existing,
  bool replace = true,
  DateTime? now,
}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final have = existing.map((r) => r.id).toSet();
  final byEmail = {for (final u in interns) u.email.toLowerCase().trim(): u};
  final byName = <String, AppUser>{};
  for (final u in interns) {
    byName[_nameKey(u.name)] = u;
  }
  final seen = <String>{};

  return [
    for (final r in parsed.rows)
      () {
        AppUser? who = intern;
        if (who == null && r.who != null) {
          who = r.who!.contains('@')
              ? byEmail[r.who!.toLowerCase()]
              : byName[_nameKey(r.who!)];
        }
        String? problem = r.error;
        if (problem == null && who == null) {
          problem = r.who == null
              ? 'Choose whose DTR this is'
              : 'No intern named "${r.who}"';
        }
        DateTime? tin, tout;
        var replaces = false;
        if (problem == null) {
          final d = r.day!;
          tin = DateTime(d.year, d.month, d.day, 0, r.inMin!);
          if (r.outMin != null) {
            tout = DateTime(d.year, d.month, d.day, 0, r.outMin!);
          }
          final id = '${who!.uid}_${Repo.todayKey(d)}';
          if (!d.isBefore(today)) {
            problem = 'Today or later: punch it in the app instead';
          } else if (!seen.add(id)) {
            problem = 'This day is listed twice in the file';
          } else if (have.contains(id)) {
            if (replace) {
              replaces = true;
            } else {
              problem = 'Already has a record for this day';
            }
          }
        }
        return ImportItem(
          row: r,
          intern: who,
          timeIn: tin,
          timeOut: tout,
          problem: problem,
          replaces: replaces,
        );
      }(),
  ];
}

String fmtImportDay(DateTime? d) =>
    d == null ? '—' : DateFormat('EEE, MMM d, yyyy').format(d);
