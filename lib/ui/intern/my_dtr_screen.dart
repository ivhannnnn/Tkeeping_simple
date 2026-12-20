import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/dtr.dart';
import '../../data/models.dart';
import '../common.dart';
import '../theme.dart';

/// DTR for one month: counts, every day, and a PDF download.
/// Used by the intern (My DTR) and inside the admin's intern view.
class MonthDtr extends StatefulWidget {
  final AppUser intern;
  final Program program;
  final List<DayRecord> records;
  final bool loading;
  const MonthDtr({
    super.key,
    required this.intern,
    required this.program,
    required this.records,
    this.loading = false,
  });

  @override
  State<MonthDtr> createState() => _MonthDtrState();
}

class _MonthDtrState extends State<MonthDtr> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  bool _exporting = false;

  List<DateTime> get _months {
    final now = DateTime.now();
    final set = <DateTime>{DateTime(now.year, now.month)};
    for (final r in widget.records) {
      final d = DateTime.tryParse(r.date);
      if (d != null) set.add(DateTime(d.year, d.month));
    }
    return set.toList()..sort((a, b) => b.compareTo(a));
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      await shareDtrPdf(
        intern: widget.intern,
        program: widget.program,
        records: widget.records,
        month: _month,
      );
    } catch (e) {
      if (mounted) toast(context, 'Could not make the PDF: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.program;
    final rows = widget.records.where((r) {
      final d = DateTime.tryParse(r.date);
      return d != null && d.year == _month.year && d.month == _month.month;
    }).toList();
    final s = DtrSummary.of(
      widget.records,
      p,
      since: widget.intern.createdAt,
      month: _month,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: TkTitle('Daily time record')),
            DropdownButton<DateTime>(
              value: _month,
              underline: const SizedBox(),
              items: [
                for (final m in _months)
                  DropdownMenuItem(
                    value: m,
                    child: Text(DateFormat('MMMM y').format(m)),
                  ),
              ],
              onChanged: (m) => setState(() => _month = m ?? _month),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: StatBox('${s.present}', 'Present', bg: TK.bg)),
            const SizedBox(width: 8),
            Expanded(
              child: StatBox(
                '${s.late}',
                'Late',
                color: const Color(0xFFB45309),
                bg: TK.bg,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StatBox(
                '${s.absent}',
                'Absent',
                color: const Color(0xFFB91C1C),
                bg: TK.bg,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StatBox(
                '${s.rendered.inHours}h',
                'Hours',
                color: TK.teal,
                bg: TK.bg,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (widget.loading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No punches this month.',
              style: TextStyle(color: TK.muted),
            ),
          )
        else
          for (final r in rows) DayTile(r, p),
        Container(
          padding: const EdgeInsets.only(top: 10),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: TK.line)),
          ),
          child: Text(
            'Hours exclude a ${p.lunchMinutes}-minute lunch break on days of 5 hours or more.',
            style: const TextStyle(fontSize: 12, color: TK.muted),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _exporting || rows.isEmpty ? null : _export,
          icon: const Icon(Icons.download_rounded),
          label: Text(_exporting ? 'Making PDF…' : 'Download DTR (PDF)'),
        ),
      ],
    );
  }
}

class MyDtrScreen extends StatelessWidget {
  final AppUser me;
  final Program program;
  final List<DayRecord> records;
  final bool loading;
  const MyDtrScreen({
    super.key,
    required this.me,
    required this.program,
    required this.records,
    required this.loading,
  });

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
    children: [
      TkCard(
        child: MonthDtr(
          intern: me,
          program: program,
          records: records,
          loading: loading,
        ),
      ),
    ],
  );
}
