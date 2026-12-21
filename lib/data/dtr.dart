import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'models.dart';
import 'repo.dart';

/// Counts for a DTR: present, late and absent days and hours rendered.
class DtrSummary {
  final int present;
  final int late;
  final int absent;
  final Duration rendered;
  const DtrSummary(this.present, this.late, this.absent, this.rendered);

  /// [records] for one intern. With [month], only that month counts.
  /// Absences are weekdays (Mon–Fri) with no Time In, from the day the
  /// intern registered ([since]) up to yesterday.
  factory DtrSummary.of(
    List<DayRecord> records,
    Program p, {
    DateTime? since,
    DateTime? month,
  }) {
    bool inMonth(String key) {
      if (month == null) return true;
      final d = DateTime.tryParse(key);
      return d != null && d.year == month.year && d.month == month.month;
    }

    final rs = records
        .where((r) => inMonth(r.date) && r.timeIn != null)
        .toList();
    final late = rs.where((r) => p.isLate(r.timeIn!.at!)).length;
    final total = rs.fold<Duration>(Duration.zero, (s, r) => s + p.rendered(r));

    var absent = 0;
    if (since != null) {
      final punched = rs.map((r) => r.date).toSet();
      final today = DateTime.now();
      var d = DateTime(since.year, since.month, since.day);
      if (month != null) {
        final first = DateTime(month.year, month.month, 1);
        if (d.isBefore(first)) d = first;
      }
      final end = DateTime(
        today.year,
        today.month,
        today.day,
      ); // up to yesterday
      while (d.isBefore(end)) {
        if (inMonth(Repo.todayKey(d)) &&
            d.weekday <= DateTime.friday &&
            !punched.contains(Repo.todayKey(d))) {
          absent++;
        }
        d = d.add(const Duration(days: 1));
      }
    }
    return DtrSummary(rs.length, late, absent, total);
  }
}

String fmtHm(DateTime? d) => d == null ? '' : DateFormat('h:mm a').format(d);
String fmtDur(Duration d) {
  final m = d.inMinutes < 0 ? 0 : d.inMinutes;
  return '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}m';
}

List<DayRecord> _monthRows(List<DayRecord> records, DateTime m) =>
    records.where((r) {
      final d = DateTime.tryParse(r.date);
      return d != null && d.year == m.year && d.month == m.month;
    }).toList()..sort((a, b) => a.date.compareTo(b.date));

/// One intern's DTR for month [m], as PDF widgets (header, days, totals,
/// signature lines).
List<pw.Widget> _dtrSection(
  AppUser intern,
  Program program,
  List<DayRecord> records,
  DateTime m,
) {
  final rows = _monthRows(records, m);
  final sum = DtrSummary.of(
    records,
    program,
    since: intern.createdAt,
    month: m,
  );
  final allTime = DtrSummary.of(records, program);
  final monthName = DateFormat('MMMM yyyy').format(m);
  return [
    pw.Text(
      'DAILY TIME RECORD',
      style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
    ),
    pw.SizedBox(height: 4),
    pw.Text(monthName, style: const pw.TextStyle(fontSize: 12)),
    pw.SizedBox(height: 14),
    pw.Table(
      columnWidths: {0: const pw.FixedColumnWidth(110)},
      children: [
        for (final (k, v) in [
          ('Name', intern.name),
          ('School / Course', '${intern.school} | ${intern.course}'),
          ('Company', program.name),
          ('Required hours', '${intern.requiredHours} hrs'),
          ('Rendered to date', fmtDur(allTime.rendered)),
        ])
          pw.TableRow(
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 2),
                child: pw.Text(
                  k,
                  style: const pw.TextStyle(color: PdfColors.grey700),
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 2),
                child: pw.Text(v),
              ),
            ],
          ),
      ],
    ),
    pw.SizedBox(height: 14),
    pw.TableHelper.fromTextArray(
      headers: ['Date', 'Time In', 'Time Out', 'Hours', 'Remarks'],
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
      cellStyle: const pw.TextStyle(fontSize: 10),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
      data: [
        for (final r in rows)
          [
            DateFormat('EEE, MMM d').format(DateTime.parse(r.date)),
            fmtHm(r.timeIn?.at),
            fmtHm(r.timeOut?.at),
            r.timeOut != null ? fmtDur(program.rendered(r)) : '',
            [
              if (r.timeIn != null && program.isLate(r.timeIn!.at!)) 'Late',
              if (r.timeOut == null) 'No Time Out',
              if (r.imported) 'Imported',
            ].join(', '),
          ],
      ],
    ),
    if (rows.isEmpty)
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6),
        child: pw.Text(
          'No punches this month.',
          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
        ),
      ),
    pw.SizedBox(height: 10),
    pw.Text(
      'Days present: ${sum.present}   Late: ${sum.late}   Absent: ${sum.absent}   '
      'Hours this month: ${fmtDur(sum.rendered)}',
      style: const pw.TextStyle(fontSize: 11),
    ),
    pw.Text(
      program.lunchNote,
      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
    ),
    pw.SizedBox(height: 40),
    pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        for (final who in ['Intern', 'Supervisor'])
          pw.Column(
            children: [
              pw.Container(width: 180, height: 1, color: PdfColors.black),
              pw.SizedBox(height: 4),
              pw.Text(
                '$who signature',
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
          ),
      ],
    ),
  ];
}

pw.MultiPage _page(List<pw.Widget> body) => pw.MultiPage(
  pageFormat: PdfPageFormat.a4,
  margin: const pw.EdgeInsets.all(36),
  build: (ctx) => body,
);

String _slug(String s) => s.trim().replaceAll(RegExp(r'\s+'), '_');

/// Builds the intern's DTR as a PDF and opens the phone's print / save-as-PDF
/// / share sheet.
Future<void> shareDtrPdf({
  required AppUser intern,
  required Program program,
  required List<DayRecord> records,
  DateTime? month,
}) async {
  final m = month ?? DateTime.now();
  final monthName = DateFormat('MMMM yyyy').format(m);
  final doc = pw.Document(
    title: 'DTR ${intern.name} $monthName',
    author: 'Tkeeping',
  );
  doc.addPage(_page(_dtrSection(intern, program, records, m)));
  await Printing.sharePdf(
    bytes: await doc.save(),
    filename:
        'DTR-${_slug(intern.name)}-${DateFormat('yyyy-MM').format(m)}.pdf',
  );
}

/// Every chosen intern's DTR for one month in a single PDF: a summary page
/// first, then each intern's DTR starting on its own page.
Future<Uint8List> combinedDtrPdf({
  required List<AppUser> interns,
  required Program program,
  required List<DayRecord> all,
  required DateTime month,
}) async {
  final m = DateTime(month.year, month.month);
  final monthName = DateFormat('MMMM yyyy').format(m);
  final sorted = [...interns]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  final byUid = <String, List<DayRecord>>{};
  for (final r in all) {
    byUid.putIfAbsent(r.uid, () => []).add(r);
  }

  final doc = pw.Document(
    title: 'DTR ${program.name} $monthName',
    author: 'Tkeeping',
  );
  doc.addPage(
    _page([
      pw.Text(
        'DAILY TIME RECORDS',
        style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
      ),
      pw.SizedBox(height: 4),
      pw.Text(
        '${program.name} | $monthName | ${sorted.length} interns',
        style: const pw.TextStyle(fontSize: 12),
      ),
      pw.SizedBox(height: 14),
      pw.TableHelper.fromTextArray(
        headers: [
          'Intern',
          'Present',
          'Late',
          'Absent',
          'Hours (month)',
          'Rendered / required',
        ],
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
        cellStyle: const pw.TextStyle(fontSize: 10),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
        data: [
          for (final u in sorted)
            () {
              final rs = byUid[u.uid] ?? const <DayRecord>[];
              final s = DtrSummary.of(
                rs,
                program,
                since: u.createdAt,
                month: m,
              );
              final t = DtrSummary.of(rs, program);
              return [
                u.name,
                '${s.present}',
                '${s.late}',
                '${s.absent}',
                fmtDur(s.rendered),
                '${fmtDur(t.rendered)} / ${u.requiredHours}h',
              ];
            }(),
        ],
      ),
      pw.SizedBox(height: 10),
      pw.Text(
        'Each intern\'s full DTR follows on the next pages.',
        style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
      ),
    ]),
  );
  for (final u in sorted) {
    doc.addPage(_page(_dtrSection(u, program, byUid[u.uid] ?? const [], m)));
  }
  return doc.save();
}

String combinedDtrName(Program p, DateTime m) =>
    'DTR-${_slug(p.name)}-${DateFormat('yyyy-MM').format(m)}.pdf';

/// "Alias, Ivhan Jedd" from "Ivhan Jedd Alias": last word first, as on a
/// paper logbook.
String lastFirst(String name) {
  final w = name.trim().split(RegExp(r'\s+'));
  if (w.length < 2 || name.contains(',')) return name.trim();
  return '${w.last}, ${w.sublist(0, w.length - 1).join(' ')}';
}

/// Paper-style log in / log out book: for every day someone logged in,
/// each chosen intern on one line (Last, First, same order every day) with
/// the A.M. Time In and P.M. Time Out. Blank when the intern didn't punch.
Future<Uint8List> logbookPdf({
  required List<AppUser> interns,
  required Program program,
  required List<DayRecord> all,
  required DateTime month,
}) async {
  final m = DateTime(month.year, month.month);
  final monthName = DateFormat('MMMM yyyy').format(m);
  final people = [...interns]
    ..sort(
      (a, b) =>
          lastFirst(a.name)
              .toLowerCase()
              .compareTo(lastFirst(b.name).toLowerCase()),
    );
  final uids = {for (final u in people) u.uid};
  final byDay = <String, Map<String, DayRecord>>{};
  for (final r in _monthRows(all, m)) {
    if (!uids.contains(r.uid) || r.timeIn == null) continue;
    byDay.putIfAbsent(r.date, () => {})[r.uid] = r;
  }
  final days = byDay.keys.toList()..sort();

  final bold = pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10);
  const normal = pw.TextStyle(fontSize: 10.5);
  pw.Widget cell(
    String s, {
    pw.TextStyle style = normal,
    pw.Alignment align = pw.Alignment.centerLeft,
  }) => pw.Container(
    alignment: align,
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    child: pw.Text(s, style: style),
  );
  pw.Widget head(String top, String bottom) => pw.Container(
    alignment: pw.Alignment.center,
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    child: pw.Column(
      children: [
        pw.Text(top, style: bold),
        if (bottom.isNotEmpty) pw.Text(bottom, style: bold),
      ],
    ),
  );

  final rows = <pw.TableRow>[
    pw.TableRow(
      repeat: true, // heading on every page
      decoration: const pw.BoxDecoration(color: PdfColors.grey300),
      children: [
        head('DATE', ''),
        head('NAME', ''),
        head('AM', 'Time In'),
        head('PM', 'Time Out'),
      ],
    ),
  ];
  for (final (n, d) in days.indexed) {
    final recs = byDay[d]!;
    for (final (i, u) in people.indexed) {
      final r = recs[u.uid];
      rows.add(
        pw.TableRow(
          decoration: n.isOdd
              ? const pw.BoxDecoration(color: PdfColors.grey100)
              : null,
          children: [
            cell(
              i == 0 ? DateFormat('EEE, MMM d').format(DateTime.parse(d)) : '',
              style: bold,
            ),
            cell(lastFirst(u.name)),
            cell(fmtHm(r?.timeIn?.at), align: pw.Alignment.center),
            cell(fmtHm(r?.timeOut?.at), align: pw.Alignment.center),
          ],
        ),
      );
    }
  }

  final doc = pw.Document(
    title: 'Logbook ${program.name} $monthName',
    author: 'Tkeeping',
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      header: (ctx) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 10),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'LOGBOOK',
                    style: pw.TextStyle(
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    '${program.name} | $monthName',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                ],
              ),
            ),
            pw.Text(
              'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            ),
          ],
        ),
      ),
      build: (ctx) => [
        if (days.isEmpty)
          pw.Text('No Time In or Time Out this month.')
        else
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey700, width: 0.6),
            columnWidths: const {
              0: pw.FixedColumnWidth(80),
              1: pw.FlexColumnWidth(3),
              2: pw.FlexColumnWidth(1.3),
              3: pw.FlexColumnWidth(1.3),
            },
            children: rows,
          ),
        pw.SizedBox(height: 40),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.end,
          children: [
            pw.Column(
              children: [
                pw.Container(width: 190, height: 1, color: PdfColors.black),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Supervisor signature',
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}

String logbookName(Program p, DateTime m) =>
    'Logbook-${_slug(p.name)}-${DateFormat('yyyy-MM').format(m)}.pdf';
