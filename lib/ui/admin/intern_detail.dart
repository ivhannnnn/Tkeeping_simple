import 'package:material_ui/material_ui.dart';

import '../../data/dtr.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../common.dart';
import '../intern/my_dtr_screen.dart';
import '../theme.dart';
import 'import_dtr.dart';

/// Admin's view of one intern: hours, attendance counts, today's punch
/// times, and the monthly DTR with PDF export.
class InternDetailScreen extends StatelessWidget {
  final AppUser intern;
  final Program program;
  const InternDetailScreen({
    super.key,
    required this.intern,
    required this.program,
  });

  @override
  Widget build(BuildContext context) {
    final p = program;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TK.bg,
        scrolledUnderElevation: 0,
        title: Text(intern.name),
      ),
      body: StreamBuilder<List<DayRecord>>(
        stream: Repo.instance.internRecords(p.id, intern.uid),
        builder: (context, rs) {
          if (rs.hasError) {
            return const Padding(
              padding: EdgeInsets.all(18),
              child: TkMessage('Could not load this intern\'s records.'),
            );
          }
          final records = rs.data ?? const <DayRecord>[];
          final all = DtrSummary.of(records, p, since: intern.createdAt);
          final today = records
              .where((r) => r.date == Repo.todayKey())
              .firstOrNull;
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: [
              TkCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        TkAvatar(user: intern, radius: 28),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                intern.name,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${intern.course} · ${intern.school}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: TK.muted,
                                ),
                              ),
                              Text(
                                intern.email,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: TK.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    HoursBar(
                      rendered: all.rendered,
                      required: intern.requiredHours,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: StatBox(
                            '${all.present}',
                            'Days present',
                            bg: TK.bg,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: StatBox(
                            '${all.late}',
                            'Times late',
                            color: const Color(0xFFB45309),
                            bg: TK.bg,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: StatBox(
                            '${all.absent}',
                            'Absences',
                            color: const Color(0xFFB91C1C),
                            bg: TK.bg,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TkCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const TkTitle("Today's punches"),
                    const SizedBox(height: 10),
                    if (today == null)
                      const Text(
                        'No Time In yet today.',
                        style: TextStyle(color: TK.muted),
                      )
                    else ...[
                      for (final (label, mark, color) in [
                        ('Time In', today.timeIn, TK.teal),
                        ('Time Out', today.timeOut, TK.orange),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    label,
                                    style: TextStyle(
                                      color: color,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    fmtTime(mark?.at),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  backgroundColor: Colors.white,
                ),
                onPressed: !rs.hasData
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ImportDtrScreen(
                            program: p,
                            interns: [intern],
                            all: records,
                            intern: intern,
                          ),
                        ),
                      ),
                icon: const Icon(Icons.upload_file_outlined),
                label: const Text('Import old DTR (Excel / CSV)'),
              ),
              const SizedBox(height: 14),
              TkCard(
                child: MonthDtr(
                  intern: intern,
                  program: p,
                  records: records,
                  loading: !rs.hasData,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
