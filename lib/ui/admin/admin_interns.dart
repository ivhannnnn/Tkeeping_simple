import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/dtr.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../common.dart';
import '../theme.dart';
import 'import_dtr.dart';
import 'intern_detail.dart';
import 'print_dtr.dart';

/// Admin's Interns tab: approvals, invite code, shift settings,
/// and every intern's hours.
class AdminInternsScreen extends StatefulWidget {
  final Program program;
  final List<AppUser> interns;
  final List<DayRecord> all;
  const AdminInternsScreen({
    super.key,
    required this.program,
    required this.interns,
    required this.all,
  });

  @override
  State<AdminInternsScreen> createState() => _AdminInternsScreenState();
}

class _AdminInternsScreenState extends State<AdminInternsScreen> {
  final Set<String> _busy = {};
  bool _working = false;

  Future<void> _decide(AppUser u, bool approve) async {
    setState(() => _busy.add(u.uid));
    try {
      await Repo.instance.setInternStatus(u.uid, approve);
      if (mounted) {
        toast(
          context,
          approve
              ? '${u.firstName} can now time in.'
              : '${u.firstName} was declined.',
        );
      }
    } catch (e) {
      if (mounted) toast(context, 'Could not update ${u.firstName}: $e');
    } finally {
      if (mounted) setState(() => _busy.remove(u.uid));
    }
  }

  Future<void> _run(Future<void> Function() job, String done) async {
    setState(() => _working = true);
    try {
      await job();
      if (mounted) toast(context, done);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _newCode() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Make a new invite code?'),
        content: const Text(
          'The old code stops working. Interns already registered are not affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('New code'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _run(
        () => Repo.instance.newInviteCode(widget.program),
        'New invite code ready',
      );
    }
  }

  Future<void> _setShift(bool start) async {
    final p = widget.program;
    final cur = start ? p.startMinutes : p.endMinutes;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
    );
    if (t == null) return;
    final m = t.hour * 60 + t.minute;
    final s = start ? m : p.startMinutes, e = start ? p.endMinutes : m;
    if (e <= s) {
      if (mounted) toast(context, 'Work must end after it starts.');
      return;
    }
    await _run(
      () => Repo.instance.setShift(p, start: s, end: e),
      'Shift updated',
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.program;
    final pending = widget.interns
        .where((u) => u.status == Status.pending)
        .toList();
    final approved = widget.interns
        .where((u) => u.status == Status.approved)
        .toList();
    final declined = widget.interns
        .where((u) => u.status == Status.declined)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        TkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: TkTitle('Waiting for approval')),
                  TkPill(
                    '${pending.length} waiting',
                    bg: TK.amberSoft,
                    fg: TK.amberInk,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (pending.isEmpty)
                const Text(
                  'No one is waiting. New interns appear here after they register with your code.',
                  style: TextStyle(color: TK.muted, height: 1.5),
                ),
              for (final u in pending)
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    border: Border.all(color: TK.line),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          TkAvatar(user: u, radius: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  u.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${u.course} · ${u.school}',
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
                      const SizedBox(height: 8),
                      Text(
                        '${u.email} · needs ${u.requiredHours} hrs',
                        style: const TextStyle(fontSize: 12, color: TK.muted),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: TK.errInk,
                              ),
                              onPressed: _busy.contains(u.uid)
                                  ? null
                                  : () => _decide(u, false),
                              child: const Text('Decline'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                              onPressed: _busy.contains(u.uid)
                                  ? null
                                  : () => _decide(u, true),
                              child: const Text('Approve'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TkTitle('Invite interns'),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                decoration: BoxDecoration(
                  color: TK.navy,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        p.code,
                        style: const TextStyle(
                          color: TK.cream,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: TK.cream,
                        foregroundColor: TK.navy,
                        minimumSize: const Size(80, 44),
                      ),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: p.code));
                        toast(context, 'Invite code copied');
                      },
                      child: const Text('Copy'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Interns enter this code when they register. You still approve each one.',
                      style: TextStyle(
                        fontSize: 13,
                        color: TK.muted,
                        height: 1.4,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _working ? null : _newCode,
                    child: const Text('New code'),
                  ),
                ],
              ),
              const Divider(color: TK.line, height: 20),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule, color: TK.teal),
                title: const Text(
                  'Shift',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${fmtMinutes(p.startMinutes)} – ${fmtMinutes(p.endMinutes)} · Time In after the start is Late',
                ),
                trailing: PopupMenuButton<bool>(
                  tooltip: 'Change shift',
                  onSelected: _setShift,
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: true,
                      child: Text('Change start time'),
                    ),
                    PopupMenuItem(value: false, child: Text('Change end time')),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Change',
                      style: TextStyle(
                        color: TK.teal,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(
                  Icons.lunch_dining_outlined,
                  color: TK.teal,
                ),
                title: const Text(
                  'Count lunch (12:00–1:00 PM)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  p.countLunch ? 'The lunch hour counts toward OJT hours.' : 'Time between 12:00 and 1:00 PM is left out of OJT hours.',
                ),
                value: p.countLunch,
                onChanged: _working
                    ? null
                    : (v) => _run(
                        () => Repo.instance.setCountLunch(p, v),
                        v
                            ? 'Lunch hour now counted'
                            : 'Lunch hour now left out',
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: TkTitle('All interns')),
                  Text(
                    '${approved.length} interns',
                    style: const TextStyle(fontSize: 12, color: TK.muted),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: approved.isEmpty
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PrintDtrScreen(
                            program: p,
                            interns: approved,
                            all: widget.all,
                          ),
                        ),
                      ),
                icon: const Icon(Icons.print_outlined),
                label: const Text('Print logbook / all DTRs'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: approved.isEmpty
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ImportDtrScreen(
                            program: p,
                            interns: approved,
                            all: widget.all,
                          ),
                        ),
                      ),
                icon: const Icon(Icons.upload_file_outlined),
                label: const Text('Import old DTR (Excel / CSV)'),
              ),
              const SizedBox(height: 6),
              if (approved.isEmpty)
                const Text(
                  'Approved interns appear here.',
                  style: TextStyle(color: TK.muted),
                ),
              for (final u in approved)
                InkWell(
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          u.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        HoursBar(
                          rendered: DtrSummary.of(
                            widget.all.where((r) => r.uid == u.uid).toList(),
                            p,
                          ).rendered,
                          required: u.requiredHours,
                        ),
                      ],
                    ),
                  ),
                ),
              if (declined.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Declined: ${declined.map((u) => u.name).join(', ')}',
                  style: const TextStyle(fontSize: 12, color: TK.muted),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
