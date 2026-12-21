import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/dtr.dart';
import '../data/models.dart';
import '../data/repo.dart';
import 'theme.dart';

String fmtDateKey(String key, {String pattern = 'EEE, MMM d'}) {
  final d = DateTime.tryParse(key);
  return d == null ? key : DateFormat(pattern).format(d);
}

/// Avatar + name header used at the top of both apps.
class UserHeader extends StatelessWidget {
  final AppUser me;
  final String subtitle;
  const UserHeader({super.key, required this.me, required this.subtitle});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      TkAvatar(user: me, radius: 22),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              subtitle,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: TK.muted),
            ),
            Text(
              me.name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      me.isAdmin
          ? const TkPill('Admin', bg: Color(0xFFDBEAFE), fg: Color(0xFF1E3A8A))
          : const TkPill('Intern', bg: TK.tealSoft, fg: TK.tealInk),
    ],
  );
}

/// Status chip for one day: On time / Late / On the clock / No Time Out.
TkPill dayPill(DayRecord r, Program p) {
  final today = r.date == Repo.todayKey();
  if (r.timeIn == null) {
    return const TkPill('Absent', bg: TK.errBg, fg: TK.errInk);
  }
  if (r.timeOut == null) {
    return today
        ? const TkPill(
            'On the clock',
            bg: Color(0xFFE0F2FE),
            fg: Color(0xFF075985),
          )
        : const TkPill('No Time Out', bg: TK.errBg, fg: TK.errInk);
  }
  return p.isLate(r.timeIn!.at!)
      ? const TkPill('Late', bg: TK.amberSoft, fg: TK.amberInk)
      : const TkPill('On time', bg: TK.tealSoft, fg: TK.tealInk);
}

/// One DTR row: date, in, out, hours and status.
class DayTile extends StatelessWidget {
  final DayRecord r;
  final Program p;
  const DayTile(this.r, this.p, {super.key});

  @override
  Widget build(BuildContext context) {
    final hours = r.timeOut != null ? fmtDur(p.rendered(r)) : '—';

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: TK.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 96,
                child: Text(
                  fmtDateKey(r.date),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Expanded(
                child: Text(
                  '${fmtTime(r.timeIn?.at)} – ${r.timeOut != null ? fmtTime(r.timeOut!.at) : '…'}',
                  style: const TextStyle(color: TK.ink2),
                ),
              ),
              Text(hours, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              dayPill(r, p),
              if (r.imported) ...[
                const SizedBox(width: 6),
                const TkPill('Imported', bg: TK.creamSoft, fg: TK.navy),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Small number + label box.
class StatBox extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  final Color bg;
  final Color labelColor;
  const StatBox(
    this.value,
    this.label, {
    super.key,
    this.color = TK.ink,
    this.bg = Colors.white,
    this.labelColor = TK.muted,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        Text(label, style: TextStyle(fontSize: 12, color: labelColor)),
      ],
    ),
  );
}

/// Progress of rendered vs. required OJT hours.
class HoursBar extends StatelessWidget {
  final Duration rendered;
  final int required;
  const HoursBar({super.key, required this.rendered, required this.required});

  @override
  Widget build(BuildContext context) {
    final hrs = rendered.inMinutes / 60;
    final frac = required <= 0 ? 0.0 : (hrs / required).clamp(0.0, 1.0);
    final left = (required - hrs).clamp(0, required).ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '${hrs.floor()} of $required hours',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const Spacer(),
            Text(
              left == 0 ? 'Complete' : '$left to go',
              style: const TextStyle(color: TK.muted, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: frac,
            minHeight: 10,
            backgroundColor: TK.line,
            color: TK.teal,
          ),
        ),
      ],
    );
  }
}

/// Profile tab for both roles.
class ProfileTab extends StatefulWidget {
  final AppUser me;
  final Program? program;
  const ProfileTab({super.key, required this.me, required this.program});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  bool _saving = false;

  Future<void> _pick(ImageSource source) async {
    try {
      // Shrunk on the phone before upload, so it stays small and free.
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 75,
        preferredCameraDevice: CameraDevice.front,
      );
      if (file == null) return;
      setState(() => _saving = true);
      await Repo.instance.setPhoto(widget.me.uid, await file.readAsBytes());
      if (mounted) toast(context, 'Profile photo updated');
    } catch (e) {
      if (mounted) {
        toast(context, e is AppError ? e.message : 'Could not use that photo.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _remove() async {
    setState(() => _saving = true);
    try {
      await Repo.instance.setPhoto(widget.me.uid, null);
      if (mounted) toast(context, 'Profile photo removed');
    } catch (e) {
      if (mounted) toast(context, 'Could not remove the photo.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openMenu() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () {
              Navigator.pop(ctx);
              _pick(ImageSource.camera);
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () {
              Navigator.pop(ctx);
              _pick(ImageSource.gallery);
            },
          ),
          if (widget.me.photo != null)
            ListTile(
              leading: const Icon(Icons.delete_outline, color: TK.errInk),
              title: const Text(
                'Remove photo',
                style: TextStyle(color: TK.errInk),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _remove();
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    Widget row(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(k, style: const TextStyle(color: TK.muted)),
          ),
          Expanded(
            child: Text(
              v.isEmpty ? '—' : v,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    final p = widget.program;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        TkCard(
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Semantics(
                    button: true,
                    label: 'Change profile photo',
                    child: GestureDetector(
                      onTap: _saving ? null : _openMenu,
                      child: TkAvatar(user: me, radius: 56),
                    ),
                  ),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: Material(
                      color: TK.navy,
                      shape: const CircleBorder(
                        side: BorderSide(color: Colors.white, width: 3),
                      ),
                      child: IconButton(
                        tooltip: 'Change profile photo',
                        onPressed: _saving ? null : _openMenu,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: TK.cream,
                                ),
                              )
                            : const Icon(
                                Icons.photo_camera,
                                size: 20,
                                color: TK.cream,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                me.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: TK.serif,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                me.photo == null
                    ? 'Tap the camera to add a photo'
                    : 'Tap the camera to change your photo',
                style: const TextStyle(fontSize: 13, color: TK.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TkTitle('Details'),
              const SizedBox(height: 8),
              row('Email', me.email),
              row('Role', me.isAdmin ? 'Admin' : 'Intern'),
              if (me.isAdmin) ...[
                row('Company', me.company),
                row('Position', me.position),
              ] else ...[
                row('School', me.school),
                row('Course', me.course),
                row('Required hours', '${me.requiredHours} hrs'),
              ],
              if (p != null) ...[
                row('Program', p.name),
                row(
                  'Shift',
                  '${fmtMinutes(p.startMinutes)} – ${fmtMinutes(p.endMinutes)}',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: () => Repo.instance.logout(),
          child: const Text('Log out'),
        ),
      ],
    );
  }
}

/// A user's round picture: their photo, or their initials on navy.
class TkAvatar extends StatelessWidget {
  final AppUser user;
  final double radius;
  const TkAvatar({super.key, required this.user, this.radius = 20});

  // Decoded photos, so lists and the clock tick don't decode them again.
  static final Map<String, MemoryImage> _cache = {};

  static MemoryImage? _image(AppUser u) {
    final b64 = u.photo;
    if (b64 == null || b64.isEmpty) return null;
    final key = '${u.uid}:${b64.length}:${b64.hashCode}';
    return _cache.putIfAbsent(key, () {
      _cache.removeWhere((k, _) => k.startsWith('${u.uid}:'));
      return MemoryImage(base64Decode(b64));
    });
  }

  @override
  Widget build(BuildContext context) {
    final img = _image(user);
    return CircleAvatar(
      radius: radius,
      backgroundColor: user.isAdmin ? const Color(0xFF1E3A8A) : TK.navy,
      foregroundImage: img,
      child: img == null
          ? Text(
              user.initials,
              style: TextStyle(
                color: user.isAdmin ? const Color(0xFFBFDBFE) : TK.cream,
                fontWeight: FontWeight.w600,
                fontSize: radius * 0.7,
              ),
            )
          : null,
    );
  }
}

String fmtMinutes(int m) => fmtTime(DateTime(2000, 1, 1, m ~/ 60, m % 60));

void toast(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
