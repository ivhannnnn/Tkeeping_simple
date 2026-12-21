import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../data/dtr.dart';
import '../../data/models.dart';
import '../common.dart';
import '../theme.dart';

/// Admin: pick a month and interns, then print or share every chosen
/// intern's DTR combined in one PDF.
class PrintDtrScreen extends StatefulWidget {
  final Program program;
  final List<AppUser> interns;
  final List<DayRecord> all;
  const PrintDtrScreen({
    super.key,
    required this.program,
    required this.interns,
    required this.all,
  });

  @override
  State<PrintDtrScreen> createState() => _PrintDtrScreenState();
}

class _PrintDtrScreenState extends State<PrintDtrScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late final Set<String> _picked = widget.interns.map((u) => u.uid).toSet();
  bool _busy = false;
  bool _logbook = true; // false: each intern's DTR on its own page

  List<AppUser> get _sorted =>
      [...widget.interns]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  List<DateTime> get _months {
    final now = DateTime.now();
    final set = <DateTime>{DateTime(now.year, now.month)};
    for (final r in widget.all) {
      final d = DateTime.tryParse(r.date);
      if (d != null) set.add(DateTime(d.year, d.month));
    }
    return set.toList()..sort((a, b) => b.compareTo(a));
  }

  Future<void> _go({required bool print}) async {
    final chosen = _sorted.where((u) => _picked.contains(u.uid)).toList();
    if (chosen.isEmpty) {
      toast(context, 'Choose at least one intern.');
      return;
    }
    setState(() => _busy = true);
    try {
      final bytes = _logbook
          ? await logbookPdf(
              interns: chosen,
              program: widget.program,
              all: widget.all,
              month: _month,
            )
          : await combinedDtrPdf(
              interns: chosen,
              program: widget.program,
              all: widget.all,
              month: _month,
            );
      final name = _logbook
          ? logbookName(widget.program, _month)
          : combinedDtrName(widget.program, _month);
      if (print) {
        await Printing.layoutPdf(name: name, onLayout: (_) async => bytes);
      } else {
        await Printing.sharePdf(bytes: bytes, filename: name);
      }
    } catch (e) {
      if (mounted) toast(context, 'Could not make the PDF: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final interns = _sorted;
    final allPicked = _picked.length == interns.length && interns.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: TK.bg,
        scrolledUnderElevation: 0,
        title: const Text('Print DTRs'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          TkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TkTitle('Combine DTRs in one PDF'),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.menu_book_outlined),
                      label: Text('Logbook'),
                    ),
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.person_outline),
                      label: Text('DTR per intern'),
                    ),
                  ],
                  selected: {_logbook},
                  onSelectionChanged: (v) => setState(() => _logbook = v.first),
                ),
                const SizedBox(height: 10),
                Text(
                  _logbook
                      ? 'Like the paper logbook: for each day, every intern\'s name with the AM Time In and PM Time Out.'
                      : 'A summary of everyone first, then each intern\'s DTR on its own page with signature lines.',
                  style: const TextStyle(color: TK.muted, height: 1.4),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Month',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    DropdownButton<DateTime>(
                      value: _month,
                      underline: const SizedBox(),
                      items: [
                        for (final m in _months)
                          DropdownMenuItem(
                            value: m,
                            child: Text(DateFormat('MMMM yyyy').format(m)),
                          ),
                      ],
                      onChanged: (m) => setState(() => _month = m ?? _month),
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
                Row(
                  children: [
                    Expanded(
                      child: TkTitle(
                        'Interns (${_picked.length} of ${interns.length})',
                      ),
                    ),
                    TextButton(
                      onPressed: interns.isEmpty
                          ? null
                          : () => setState(() {
                              if (allPicked) {
                                _picked.clear();
                              } else {
                                _picked.addAll(interns.map((u) => u.uid));
                              }
                            }),
                      child: Text(allPicked ? 'Clear' : 'Select all'),
                    ),
                  ],
                ),
                if (interns.isEmpty)
                  const Text(
                    'No approved interns yet.',
                    style: TextStyle(color: TK.muted),
                  ),
                for (final u in interns)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _picked.contains(u.uid),
                    onChanged: (v) => setState(
                      () => v == true
                          ? _picked.add(u.uid)
                          : _picked.remove(u.uid),
                    ),
                    secondary: TkAvatar(user: u, radius: 18),
                    title: Text(u.name),
                    subtitle: Text(
                      '${u.course} · ${u.school}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _busy ? null : () => _go(print: true),
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.print_outlined),
            label: const Text('Print'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _busy ? null : () => _go(print: false),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Save / share PDF'),
          ),
        ],
      ),
    );
  }
}
