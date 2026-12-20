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

/// Builds the intern's DTR as a PDF and opens the phone's print / save-as-PDF
/// / share sheet.
Future<void> shareDtrPdf({
  required AppUser intern,
  required Program program,
  required List<DayRecord> records,
  DateTime? month,
}) async {
  final m = month ?? DateTime.now();
  final rows = records.where((r) {
    final d = DateTime.tryParse(r.date);
    return d != null && d.year == m.year && d.month == m.month;
  }).toList()..sort((a, b) => a.date.compareTo(b.date));
  final sum = DtrSummary.of(
    records,
    program,
    since: intern.createdAt,
    month: m,
  );
  final allTime = DtrSummary.of(records, program);
  final monthName = DateFormat('MMMM yyyy').format(m);

  final doc = pw.Document(
    title: 'DTR ${intern.name} $monthName',
    author: 'Tkeeping',
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build: (ctx) => [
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
              ('School / Course', '${intern.school} · ${intern.course}'),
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
          headerStyle: pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            fontSize: 10,
          ),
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
                ].join(', '),
              ],
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Text(
          'Days present: ${sum.present}   Late: ${sum.late}   Absent: ${sum.absent}   '
          'Hours this month: ${fmtDur(sum.rendered)}',
          style: const pw.TextStyle(fontSize: 11),
        ),
        pw.Text(
          'Hours exclude a ${program.lunchMinutes}-minute lunch break on days of 5 hours or more.',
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
      ],
    ),
  );
  final bytes = await doc.save();
  await Printing.sharePdf(
    bytes: bytes,
    filename:
        'DTR-${intern.name.replaceAll(RegExp(r'\s+'), '_')}-${DateFormat('yyyy-MM').format(m)}.pdf',
  );
}
