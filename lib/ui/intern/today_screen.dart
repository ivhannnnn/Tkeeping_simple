import 'dart:async';
import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/dtr.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../common.dart';
import '../theme.dart';

/// Intern's Today: clock, shift, Time In / Time Out, OJT hours, today's record.
class TodayScreen extends StatefulWidget {
  final AppUser me;
  final Program program;
  final List<DayRecord> records;
  const TodayScreen({
    super.key,
    required this.me,
    required this.program,
    required this.records,
  });

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  late Timer _tick;
  DateTime _now = DateTime.now();
  String? _busy; // 'in' / 'out' while the punch is saved
  late Stream<DayRecord?> _today;

  @override
  void initState() {
    super.initState();
    _today = Repo.instance.todayStream(widget.me.uid);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      final n = DateTime.now();
      // At midnight, follow the new day's record (Time In unlocks again).
      if (Repo.todayKey(n) != Repo.todayKey(_now)) {
        _today = Repo.instance.todayStream(widget.me.uid);
      }
      setState(() => _now = n);
    });
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  Future<void> _punch(bool timeIn) async {
    setState(() => _busy = timeIn ? 'in' : 'out');
    try {
      await Repo.instance.punch(widget.me, timeIn: timeIn);
      if (mounted) await _confirm(timeIn);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _confirm(bool timeIn) {
    final color = timeIn ? TK.teal : TK.orange;
    final now = DateTime.now();
    final late = timeIn && widget.program.isLate(now);
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        icon: CircleAvatar(
          radius: 32,
          backgroundColor: timeIn ? TK.tealSoft : TK.orangeSoft,
          child: Icon(Icons.check_rounded, size: 34, color: color),
        ),
        title: Text(timeIn ? 'You are timed in!' : 'You are timed out!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${timeIn ? 'Your Time In' : 'Your Time Out'} was recorded at ${fmtTime(now)}.'
              '${late ? ' This counts as late (shift starts ${fmtMinutes(widget.program.startMinutes)}).' : ''}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, height: 1.5, color: TK.ink2),
            ),
          ],
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: color),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.program;
    final total = DtrSummary.of(widget.records, p).rendered;
    return StreamBuilder<DayRecord?>(
      stream: _today,
      builder: (context, snap) {
        final rec = snap.data;
        final tin = rec?.timeIn, tout = rec?.timeOut;
        final loading = snap.connectionState == ConnectionState.waiting;

        String status;
        Color pillBg, pillFg;
        String hint;
        if (tin == null) {
          status = 'Not clocked in';
          pillBg = TK.amberSoft;
          pillFg = TK.amberInk;
          hint = 'Tap Time In to start your day. Time Out unlocks after.';
        } else if (tout == null) {
          status = 'On the clock · ${fmtDuration(_now.difference(tin.at!))}';
          pillBg = TK.tealSoft;
          pillFg = TK.tealInk;
          hint = 'You are timed in. Tap Time Out when your day ends.';
        } else {
          status = 'Done for today · ${fmtDur(p.rendered(rec!))}';
          pillBg = TK.line;
          pillFg = TK.ink2;
          hint = 'Both punches used. Time In unlocks tomorrow.';
        }
        if (_busy != null) hint = 'Saving…';
        final inEnabled = !loading && tin == null && _busy == null;
        final outEnabled =
            !loading && tin != null && tout == null && _busy == null;
        final h = _now.hour % 12 == 0 ? 12 : _now.hour % 12;

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            TkCard(
              color: TK.navy,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DateFormat('EEEE, MMMM d, y').format(_now),
                    style: const TextStyle(color: TK.onNavyMuted, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '$h:${_now.minute.toString().padLeft(2, '0')}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 50,
                          fontWeight: FontWeight.w700,
                          height: 1,
                        ),
                      ),
                      Text(
                        ':${_now.second.toString().padLeft(2, '0')}',
                        style: const TextStyle(color: TK.cream, fontSize: 20),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _now.hour < 12 ? 'AM' : 'PM',
                        style: const TextStyle(
                          color: TK.onNavyMuted,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TkPill(status, bg: pillBg, fg: pillFg),
                      TkPill(
                        'Shift ${fmtMinutes(p.startMinutes)} – ${fmtMinutes(p.endMinutes)}',
                        bg: TK.navyLine,
                        fg: TK.cream,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TkCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _PunchButton(
                          label: _busy == 'in' ? 'Saving…' : 'Time In',
                          sub: tin != null
                              ? 'Done · ${fmtTime(tin.at)}'
                              : 'Start your day',
                          icon: Icons.login_rounded,
                          color: TK.teal,
                          active: inEnabled || _busy == 'in',
                          onTap: inEnabled ? () => _punch(true) : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _PunchButton(
                          label: _busy == 'out' ? 'Saving…' : 'Time Out',
                          sub: tout != null
                              ? 'Done · ${fmtTime(tout.at)}'
                              : (tin != null
                                    ? 'End your day'
                                    : 'After Time In'),
                          icon: Icons.logout_rounded,
                          color: TK.orange,
                          active: outEnabled || _busy == 'out',
                          onTap: outEnabled ? () => _punch(false) : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: TK.muted, fontSize: 14),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _HoursCard(rendered: total, required: widget.me.requiredHours),
            const SizedBox(height: 14),
            TkCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TkTitle("Today's record"),
                  const SizedBox(height: 12),
                  _RecordLine(
                    label: 'Time In',
                    color: TK.teal,
                    mark: tin,
                    badge: tin == null
                        ? null
                        : (p.isLate(tin.at!) ? 'Late' : 'On time'),
                  ),
                  const Divider(height: 24, color: TK.line),
                  _RecordLine(label: 'Time Out', color: TK.orange, mark: tout),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HoursCard extends StatelessWidget {
  final Duration rendered;
  final int required;
  const _HoursCard({required this.rendered, required this.required});

  @override
  Widget build(BuildContext context) {
    final hrs = rendered.inMinutes / 60;
    final frac = required <= 0 ? 0.0 : (hrs / required).clamp(0.0, 1.0);
    final left = math.max(0, (required - hrs).ceil());
    final days = (left / 8).ceil();
    return TkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: TkTitle('OJT hours')),
              Text(
                'Required: $required hrs',
                style: const TextStyle(fontSize: 12, color: TK.muted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 108,
                height: 108,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: frac,
                        strokeWidth: 12,
                        backgroundColor: TK.line,
                        color: TK.teal,
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(frac * 100).round()}%',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Text(
                          'done',
                          style: TextStyle(fontSize: 11, color: TK.muted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${hrs.floor()} hrs',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                    const Text(
                      'rendered so far',
                      style: TextStyle(fontSize: 13, color: TK.muted),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      left == 0 ? 'Complete!' : '$left hrs to go',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: TK.orange,
                      ),
                    ),
                    if (left > 0)
                      Text(
                        'about $days working days at 8 hrs/day',
                        style: const TextStyle(fontSize: 13, color: TK.muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PunchButton extends StatelessWidget {
  final String label;
  final String sub;
  final IconData icon;
  final Color color;
  final bool active;
  final VoidCallback? onTap;
  const _PunchButton({
    required this.label,
    required this.sub,
    required this.icon,
    required this.color,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = active ? Colors.white : TK.muted;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Material(
        color: active ? color : TK.bg,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            height: 124,
            decoration: active
                ? null
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFFCBD5E1),
                      width: 1.5,
                    ),
                  ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: fg, size: 28),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sub,
                  style: TextStyle(
                    color: fg,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecordLine extends StatelessWidget {
  final String label;
  final Color color;
  final PunchMark? mark;
  final String? badge;
  const _RecordLine({
    required this.label,
    required this.color,
    required this.mark,
    this.badge,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          if (badge != null) ...[
            const SizedBox(width: 8),
            badge == 'Late'
                ? const TkPill('Late', bg: TK.amberSoft, fg: TK.amberInk)
                : const TkPill('On time', bg: TK.tealSoft, fg: TK.tealInk),
          ],
          const Spacer(),
          Text(
            fmtTime(mark?.at),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ],
      ),
      const SizedBox(height: 3),
      SelectableText(
        mark == null ? 'Not yet recorded' : 'Recorded',
        style: const TextStyle(fontSize: 12, color: TK.muted),
      ),
    ],
  );
}
