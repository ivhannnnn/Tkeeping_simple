import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/dtr.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../common.dart';
import '../theme.dart';
import 'intern_detail.dart';

enum _Filter { all, inNow, late, notIn }

/// Admin's Today: who is in, who is late, who hasn't come.
class AdminTodayScreen extends StatefulWidget {
  final Program program;
  final List<AppUser> interns;
  final List<DayRecord> all;
  final VoidCallback openInterns;
  const AdminTodayScreen({
    super.key,
    required this.program,
    required this.interns,
    required this.all,
    required this.openInterns,
  });

  @override
  State<AdminTodayScreen> createState() => _AdminTodayScreenState();
}

class _AdminTodayScreenState extends State<AdminTodayScreen> {
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final p = widget.program;
    final today = Repo.todayKey();
    final approved = widget.interns
        .where((u) => u.status == Status.approved)
        .toList();
    final pending = widget.interns
        .where((u) => u.status == Status.pending)
        .length;
    final byUid = {
      for (final r in widget.all.where((r) => r.date == today)) r.uid: r,
    };

    bool present(AppUser u) => byUid[u.uid]?.timeIn != null;
    bool onClock(AppUser u) => present(u) && byUid[u.uid]!.timeOut == null;
    bool late(AppUser u) => present(u) && p.isLate(byUid[u.uid]!.timeIn!.at!);

    final shown = approved.where(
      (u) => switch (_filter) {
        _Filter.all => true,
        _Filter.inNow => onClock(u),
        _Filter.late => late(u),
        _Filter.notIn => !present(u),
      },
    );

    Widget chip(_Filter f, String label) => ChoiceChip(
      label: Text(label),
      selected: _filter == f,
      showCheckmark: false,
      selectedColor: TK.ink,
      labelStyle: TextStyle(
        color: _filter == f ? Colors.white : TK.ink2,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) => setState(() => _filter = f),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        if (pending > 0) ...[
          Material(
            color: TK.amberSoft,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: widget.openInterns,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.person_add_alt_1_outlined,
                      color: TK.amberInk,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '$pending intern${pending == 1 ? ' is' : 's are'} waiting for your approval',
                        style: const TextStyle(
                          color: TK.amberInk,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const Text(
                      'Review',
                      style: TextStyle(
                        color: TK.amberInk,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        TkCard(
          color: TK.navy,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      "Today's attendance",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    DateFormat('EEE, MMM d').format(DateTime.now()),
                    style: const TextStyle(color: TK.onNavyMuted, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Two rows of two; each box grows to fit its text.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: StatBox(
                        '${approved.where(present).length} / ${approved.length}',
                        'Present',
                        color: Colors.white,
                        bg: TK.navy2,
                        labelColor: TK.onNavyMuted,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatBox(
                        '${approved.where(onClock).length}',
                        'On the clock',
                        color: const Color(0xFF7EE7D6),
                        bg: TK.navy2,
                        labelColor: TK.onNavyMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: StatBox(
                        '${approved.where(late).length}',
                        'Late (after ${fmtMinutes(p.startMinutes)})',
                        color: const Color(0xFFFCD34D),
                        bg: TK.navy2,
                        labelColor: TK.onNavyMuted,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: StatBox(
                        '${approved.where((u) => !present(u)).length}',
                        'Not in yet',
                        color: const Color(0xFFFCA5A5),
                        bg: TK.navy2,
                        labelColor: TK.onNavyMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: TK.navyLine, height: 24),
              Row(
                children: [
                  const Text(
                    'Intern invite code',
                    style: TextStyle(color: TK.onNavyMuted, fontSize: 13),
                  ),
                  const Spacer(),
                  Text(
                    p.code,
                    style: const TextStyle(
                      color: TK.cream,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy invite code',
                    icon: const Icon(
                      Icons.copy,
                      size: 18,
                      color: TK.onNavyMuted,
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: p.code));
                      toast(context, 'Invite code copied');
                    },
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
              const TkTitle('Interns today'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  chip(_Filter.all, 'All ${approved.length}'),
                  chip(_Filter.inNow, 'In ${approved.where(onClock).length}'),
                  chip(_Filter.late, 'Late ${approved.where(late).length}'),
                  chip(
                    _Filter.notIn,
                    'Not in ${approved.where((u) => !present(u)).length}',
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (approved.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    'No interns yet. Share the invite code ${p.code} so they can register.',
                    style: const TextStyle(color: TK.muted),
                  ),
                )
              else if (shown.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    'No one in this group right now.',
                    style: TextStyle(color: TK.muted),
                  ),
                ),
              for (final u in shown)
                _InternTodayRow(
                  u: u,
                  p: p,
                  today: byUid[u.uid],
                  rendered: DtrSummary.of(
                    widget.all.where((r) => r.uid == u.uid).toList(),
                    p,
                  ).rendered,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InternTodayRow extends StatelessWidget {
  final AppUser u;
  final Program p;
  final DayRecord? today;
  final Duration rendered;
  const _InternTodayRow({
    required this.u,
    required this.p,
    required this.today,
    required this.rendered,
  });

  @override
  Widget build(BuildContext context) {
    final r = today;
    TkPill pill;
    if (r?.timeOut != null) {
      pill = TkPill(
        'Out · ${fmtTime(r!.timeOut!.at)}',
        bg: TK.orangeSoft,
        fg: const Color(0xFF9A3412),
      );
    } else if (r?.timeIn != null) {
      pill = p.isLate(r!.timeIn!.at!)
          ? TkPill(
              'Late · ${fmtTime(r.timeIn!.at)}',
              bg: TK.amberSoft,
              fg: TK.amberInk,
            )
          : TkPill(
              'In · ${fmtTime(r.timeIn!.at)}',
              bg: TK.tealSoft,
              fg: TK.tealInk,
            );
    } else {
      pill = const TkPill('Not in yet', bg: TK.bg, fg: TK.muted);
    }
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => InternDetailScreen(intern: u, program: p),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: TK.line)),
        ),
        child: Row(
          children: [
            TkAvatar(user: u, radius: 19),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    u.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${u.course} · ${rendered.inHours} / ${u.requiredHours} hrs',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: TK.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            pill,
          ],
        ),
      ),
    );
  }
}
