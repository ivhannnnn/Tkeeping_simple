import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/dtr_import.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../data/xlsx_reader.dart';
import '../common.dart';
import '../theme.dart';

/// Admin: bring in an intern's old DTR (days before they used the app)
/// from an Excel or CSV file. Shows every row first; nothing is saved until
/// the admin taps Import.
class ImportDtrScreen extends StatefulWidget {
  final Program program;
  final List<AppUser> interns; // approved interns
  final List<DayRecord> all; // existing records, to skip days already saved
  final AppUser? intern; // opened from one intern's page
  const ImportDtrScreen({
    super.key,
    required this.program,
    required this.interns,
    required this.all,
    this.intern,
  });

  @override
  State<ImportDtrScreen> createState() => _ImportDtrScreenState();
}

class _ImportDtrScreenState extends State<ImportDtrScreen> {
  String? _fileName;
  List<SheetData> _sheets = const [];
  int _sheet = 0;
  DateTime? _month;
  late AppUser? _intern = widget.intern;
  bool _reading = false;
  bool _replace = true; // replace days that already have a record
  int? _saving; // rows saved so far while importing
  String? _error;

  ParseResult? get _parsed => _sheets.isEmpty
      ? null
      : parseDtrRows(_sheets[_sheet].rows, month: _month);

  Future<void> _pick() async {
    setState(() {
      _reading = true;
      _error = null;
    });
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['xlsx', 'csv', 'tsv', 'txt', 'xls'],
      );
      if (files.isEmpty) return;
      final f = files.first;
      final sheets = readDtrFile(f.name, await f.readAsBytes());
      if (sheets.isEmpty) throw const FormatException('The file is empty.');
      // Start on the first sheet that has DTR rows.
      var start = 0;
      for (var i = 0; i < sheets.length; i++) {
        if (parseDtrRows(sheets[i].rows).rows.isNotEmpty) {
          start = i;
          break;
        }
      }
      final guess = parseDtrRows(sheets[start].rows).monthGuess;
      setState(() {
        _fileName = f.name;
        _sheets = sheets;
        _sheet = start;
        _month = guess;
      });
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Could not read that file: $e');
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _import(List<ImportItem> ready) async {
    final replacing = ready.where((i) => i.replaces).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Import ${ready.length} days?'),
        content: Text(
          '${replacing > 0 ? '$replacing of them already have a record: those records are replaced by the file\'s times. ' : ''}'
          'Imported days are marked "Imported" and count toward rendered hours. Check the list first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _saving = 0);
    try {
      final n = await Repo.instance.importPunches(
        widget.program,
        ready,
        onProgress: (d) {
          if (mounted) setState(() => _saving = d);
        },
      );
      if (!mounted) return;
      toast(
        context,
        n == ready.length
            ? 'Imported $n days.'
            : 'Imported $n of ${ready.length} days. The rest could not be saved; try again.',
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  List<DateTime> get _monthChoices {
    final now = DateTime.now();
    return [for (var i = 0; i < 24; i++) DateTime(now.year, now.month - i)];
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _parsed;
    final items = parsed == null
        ? const <ImportItem>[]
        : planImport(
            parsed,
            interns: widget.interns,
            intern: parsed.hasWho && widget.intern == null ? null : _intern,
            existing: widget.all,
            replace: _replace,
          );
    final ready = items.where((i) => i.ok).toList();
    final replacing = ready.where((i) => i.replaces).length;
    final skipped = items.length - ready.length;
    final busy = _saving != null;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TK.bg,
        scrolledUnderElevation: 0,
        title: Text(
          widget.intern == null
              ? 'Import old DTR'
              : 'Import DTR · ${widget.intern!.firstName}',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          TkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TkTitle('From Excel or CSV'),
                const SizedBox(height: 6),
                const Text(
                  'Make the first row the headings Date, Name, Time In, Time Out, then one row per intern per day. '
                  'Write each name exactly as the intern registered it.',
                  style: TextStyle(color: TK.muted, height: 1.45),
                ),
                const SizedBox(height: 10),
                Table(
                  border: TableBorder.all(color: TK.line),
                  defaultColumnWidth: const IntrinsicColumnWidth(),
                  children: [
                    for (final (i, row) in const [
                      ['Date', 'Name', 'Time In', 'Time Out'],
                      ['11/03/2026', 'Ana Cruz', '8:00 AM', '5:00 PM'],
                      ['11/03/2026', 'Ben Reyes', '7:55 AM', '5:00 PM'],
                      ['11/04/2026', 'Ana Cruz', '8:10 AM', '5:00 PM'],
                    ].indexed)
                      TableRow(
                        decoration: BoxDecoration(
                          color: i == 0 ? TK.creamSoft : Colors.white,
                        ),
                        children: [
                          for (final c in row)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              child: Text(
                                c,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: i == 0
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Save it as .xlsx or .csv (Excel: Save As; Google Sheets: File → Download).',
                  style: TextStyle(fontSize: 12, color: TK.muted),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _reading || busy ? null : _pick,
                  icon: const Icon(Icons.upload_file_outlined),
                  label: Text(_fileName == null ? 'Choose file' : _fileName!),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  TkMessage(_error!),
                ],
              ],
            ),
          ),
          if (parsed != null) ...[
            const SizedBox(height: 14),
            TkCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_sheets.length > 1)
                    _Setting(
                      'Sheet',
                      DropdownButton<int>(
                        value: _sheet,
                        underline: const SizedBox(),
                        items: [
                          for (var i = 0; i < _sheets.length; i++)
                            DropdownMenuItem(
                              value: i,
                              child: Text(_sheets[i].name),
                            ),
                        ],
                        onChanged: busy
                            ? null
                            : (i) => setState(() {
                                _sheet = i ?? 0;
                                _month = parseDtrRows(_sheets[_sheet].rows)
                                    .monthGuess;
                              }),
                      ),
                    ),
                  if (!parsed.hasWho || widget.intern != null)
                    _Setting(
                      'Whose DTR',
                      DropdownButton<AppUser>(
                        value: _intern == null
                            ? null
                            : widget.interns
                                  .where((u) => u.uid == _intern!.uid)
                                  .firstOrNull,
                        hint: const Text('Choose intern'),
                        underline: const SizedBox(),
                        items: [
                          for (final u in widget.interns)
                            DropdownMenuItem(value: u, child: Text(u.name)),
                        ],
                        onChanged: busy || widget.intern != null
                            ? null
                            : (u) => setState(() => _intern = u),
                      ),
                    ),
                  if (parsed.needsMonth || _month != null)
                    _Setting(
                      'Month (file has day numbers)',
                      DropdownButton<DateTime>(
                        value: _month == null
                            ? null
                            : _monthChoices
                                  .where(
                                    (m) =>
                                        m.year == _month!.year &&
                                        m.month == _month!.month,
                                  )
                                  .firstOrNull,
                        hint: const Text('Choose month'),
                        underline: const SizedBox(),
                        items: [
                          for (final m in _monthChoices)
                            DropdownMenuItem(
                              value: m,
                              child: Text(DateFormat('MMM yyyy').format(m)),
                            ),
                        ],
                        onChanged: busy
                            ? null
                            : (m) => setState(() => _month = m),
                      ),
                    ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _replace,
                    onChanged: busy
                        ? null
                        : (v) => setState(() => _replace = v),
                    title: const Text(
                      'Replace days that already have a record',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'On: the file\'s times overwrite what is saved for that day. Off: those days are skipped.',
                    ),
                  ),
                  Text(
                    parsed.columns,
                    style: const TextStyle(fontSize: 12, color: TK.muted),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      TkPill(
                        '${ready.length} ready',
                        bg: TK.tealSoft,
                        fg: TK.tealInk,
                      ),
                      const SizedBox(width: 8),
                      if (replacing > 0) ...[
                        TkPill(
                          '$replacing replace',
                          bg: TK.creamSoft,
                          fg: TK.navy,
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (skipped > 0)
                        TkPill(
                          '$skipped skipped',
                          bg: TK.amberSoft,
                          fg: TK.amberInk,
                        ),
                    ],
                  ),
                  if (items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'No DTR rows found. Check that the file has Date, Time In and Time Out columns.',
                        style: TextStyle(color: TK.muted),
                      ),
                    ),
                  for (final it in items.take(300)) _Row(it, parsed.hasWho),
                  if (items.length > 300)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        '…and ${items.length - 300} more rows.',
                        style: const TextStyle(color: TK.muted),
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
              onPressed: ready.isEmpty || busy ? null : () => _import(ready),
              icon: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_done_outlined),
              label: Text(
                busy
                    ? 'Saving $_saving of ${ready.length}…'
                    : 'Import ${ready.length} days',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Setting extends StatelessWidget {
  final String label;
  final Widget child;
  const _Setting(this.label, this.child);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
      Flexible(child: child),
    ],
  );
}

class _Row extends StatelessWidget {
  final ImportItem it;
  final bool showWho;
  const _Row(this.it, this.showWho);

  @override
  Widget build(BuildContext context) {
    final r = it.row;
    final times = r.inMin == null
        ? ''
        : '${fmtMinutes(r.inMin!)} – ${r.outMin == null ? 'no Time Out' : fmtMinutes(r.outMin!)}';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: TK.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            it.ok ? Icons.check_circle : Icons.remove_circle_outline,
            size: 18,
            color: it.ok ? TK.teal : TK.amberInk,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${fmtImportDay(r.day)}${showWho ? ' · ${it.intern?.name ?? r.who ?? '?'}' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (times.isNotEmpty)
                  Text(
                    times,
                    style: const TextStyle(fontSize: 12, color: TK.muted),
                  ),
                if (it.replaces)
                  const Text(
                    'Replaces the record saved for this day',
                    style: TextStyle(fontSize: 12, color: TK.navy),
                  ),
                if (!it.ok)
                  Text(
                    'Row ${r.line}: ${it.problem}',
                    style: const TextStyle(fontSize: 12, color: TK.amberInk),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
