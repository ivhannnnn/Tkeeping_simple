import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tping/data/dtr_import.dart';
import 'package:tping/data/models.dart';

AppUser intern(String uid, String name, String email) => AppUser(
  uid: uid,
  role: Role.intern,
  status: Status.approved,
  name: name,
  email: email,
  programId: 'p',
  requiredHours: 486,
);

final ana = intern('a', 'Ana Cruz', 'ana@test.com');
final ben = intern('b', 'Ben Reyes', 'ben@test.com');
final now = DateTime(2026, 12, 21, 9);

String hm(int? m) =>
    m == null ? '-' : '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';

void main() {
  for (final file in ['old_dtr.csv', 'old_dtr.xlsx', 'excel_typed.xlsx']) {
    test('reads an Email / Date / Time In / Time Out file ($file)', () {
      final sheets = readDtrFile(
        file,
        File('test/fixtures/$file').readAsBytesSync(),
      );
      // excel_typed.xlsx has a notes sheet first; use the sheet with rows.
      final sheet = sheets.lastWhere((s) => s.rows.length > 1);
      final parsed = parseDtrRows(sheet.rows);
      expect(parsed.hasWho, isTrue);
      expect(parsed.rows.length, 3);
      expect(
        [
          for (final r in parsed.rows)
            '${r.who} ${r.day} ${hm(r.inMin)} ${hm(r.outMin)}',
        ],
        [
          'ana@test.com 2026-11-03 00:00:00.000 8:00 17:00',
          'ana@test.com 2026-11-04 00:00:00.000 8:15 17:00',
          'ben@test.com 2026-11-03 00:00:00.000 7:55 -',
        ],
      );
      final plan = planImport(
        parsed,
        interns: [ana, ben],
        existing: const [],
        now: now,
      );
      expect(plan.every((i) => i.ok), isTrue);
      expect(plan.map((i) => i.docId).toList(), [
        'a_2026-11-03',
        'a_2026-11-04',
        'b_2026-11-03',
      ]);
      expect(plan.first.timeOut, DateTime(2026, 11, 3, 17));
    });
  }

  for (final file in ['form48.csv', 'form48.xlsx']) {
    test('reads the A.M./P.M. DTR form with day numbers ($file)', () {
      final sheets = readDtrFile(
        file,
        File('test/fixtures/$file').readAsBytesSync(),
      );
      final parsed = parseDtrRows(sheets.first.rows);
      expect(parsed.hasWho, isFalse);
      expect(parsed.monthGuess, DateTime(2026, 11));
      expect(parsed.rows.length, 2); // blank day 5 and TOTAL skipped
      expect(
        parsed.rows.map((r) => '${r.day!.day} ${hm(r.inMin)} ${hm(r.outMin)}'),
        ['3 8:00 17:00', '4 8:10 17:30'],
      );
      // Without choosing an intern, nothing is ready.
      expect(
        planImport(
          parsed,
          interns: [ana],
          existing: const [],
          now: now,
        ).any((i) => i.ok),
        isFalse,
      );
      final plan = planImport(
        parsed,
        interns: [ana],
        intern: ana,
        existing: const [],
        now: now,
      );
      expect(plan.every((i) => i.ok), isTrue);
    });
  }

  test('skips existing days, duplicates, future days and unknown interns', () {
    final parsed = parseDtrRows([
      ['Name', 'Date', 'In', 'Out'],
      ['Cruz, Ana', '2026-11-03', '08:00', '17:00'],
      ['Ana Cruz', '2026-11-05', '8am', '5pm'],
      ['Ana Cruz', '2026-11-05', '8am', '5pm'],
      ['Ana Cruz', '2026-12-21', '8am', '5pm'],
      ['Zed', '2026-11-06', '8am', '5pm'],
      ['Ana Cruz', '2026-11-07', '5pm', '8am'],
      ['Ana Cruz', 'someday', '8am', '5pm'],
      ['Ana Cruz', 'Nov 9, 2026', '8:00', '4:30'],
    ]);
    final existing = [
      DayRecord(
        id: 'a_2026-11-03',
        uid: 'a',
        name: 'Ana Cruz',
        programId: 'p',
        date: '2026-11-03',
        timeIn: null,
        timeOut: null,
      ),
    ];
    final plan = planImport(
      parsed,
      interns: [ana],
      existing: existing,
      replace: false,
      now: now,
    );
    expect(plan.map((i) => i.problem).toList(), [
      'Already has a record for this day',
      null,
      'This day is listed twice in the file',
      'Today or later: punch it in the app instead',
      'No intern named "Zed"',
      'Time Out is before Time In',
      'Can\'t read the date "someday"',
      null,
    ]);
    expect(plan.last.timeOut, DateTime(2026, 11, 9, 16, 30));
  });

  test('reads the Date, Name, Time In, Time Out format', () {
    final parsed = parseDtrRows([
      ['Date', 'Name', 'Time In', 'Time Out'],
      ['11/03/2026', 'Ana Cruz', '8:00 AM', '5:00 PM'],
      ['11/03/2026', 'ben reyes', '7:55 AM', '5:00 PM'],
      ['11/04/2026', 'Ana Cruz', '8:10 AM', ''],
    ]);
    final plan = planImport(
      parsed,
      interns: [ana, ben],
      existing: const [],
      now: now,
    );
    expect(plan.map((i) => i.problem), [null, null, null]);
    expect(plan.map((i) => i.docId), [
      'a_2026-11-03',
      'b_2026-11-03',
      'a_2026-11-04',
    ]);
    expect(plan[1].timeIn, DateTime(2026, 11, 3, 7, 55));
    expect(plan[2].timeOut, isNull);
  });

  test('replaces days that already have a record by default', () {
    final parsed = parseDtrRows([
      ['Date', 'Name', 'Time In', 'Time Out'],
      ['2026-11-03', 'Ana Cruz', '9:00 AM', '6:00 PM'],
      ['2026-11-04', 'Ana Cruz', '8:00 AM', '5:00 PM'],
    ]);
    final existing = [
      DayRecord(
        id: 'a_2026-11-03',
        uid: 'a',
        name: 'Ana Cruz',
        programId: 'p',
        date: '2026-11-03',
        timeIn: null,
        timeOut: null,
      ),
    ];
    final plan = planImport(
      parsed,
      interns: [ana],
      existing: existing,
      now: now,
    );
    expect(plan.every((i) => i.ok), isTrue);
    expect(plan.map((i) => i.replaces), [true, false]);
  });
}
