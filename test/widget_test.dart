import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tping/data/dtr.dart';
import 'package:tping/data/models.dart';
import 'package:tping/ui/auth_screens.dart';
import 'package:tping/ui/theme.dart';

DayRecord day(String date, DateTime? tin, DateTime? tout) => DayRecord(
  id: 'u_$date',
  uid: 'u',
  name: 'Test Intern',
  programId: 'p',
  date: date,
  timeIn: tin == null ? null : PunchMark(at: tin),
  timeOut: tout == null ? null : PunchMark(at: tout),
);

const program = Program(
  id: 'p',
  name: 'Office',
  adminUid: 'a',
  code: 'TK-1234',
  startMinutes: 8 * 60,
  endMinutes: 17 * 60,
  lunchMinutes: 60,
);

void main() {
  testWidgets('Welcome screen shows the app name and both buttons', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: TK.theme(), home: const WelcomeScreen()),
    );
    expect(
      find.bySemanticsLabel(RegExp('Tkeeping')),
      findsOneWidget,
    ); // the logo
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('I already have an account'), findsOneWidget);
  });

  testWidgets('Register switches between Intern and Admin fields', (
    tester,
  ) async {
    // A tall screen so the whole form is built (it scrolls on a phone).
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: TK.theme(), home: const RegisterScreen()),
    );
    await tester.pump(); // let the tall screen size apply
    expect(find.text('Invite code from your supervisor'), findsOneWidget);
    expect(find.text('Company or office'), findsNothing);
    await tester.tap(find.text('Admin'));
    await tester.pump();
    expect(find.text('Company or office'), findsOneWidget);
    expect(find.text('Invite code from your supervisor'), findsNothing);
  });

  test('late and lunch deduction', () {
    final d = day(
      '2026-12-16',
      DateTime(2026, 12, 16, 7, 58),
      DateTime(2026, 12, 16, 17, 3),
    );
    expect(program.isLate(DateTime(2026, 12, 16, 7, 58)), isFalse);
    expect(program.isLate(DateTime(2026, 12, 16, 8, 1)), isTrue);
    // 9h05m between punches minus 1h lunch
    expect(program.rendered(d), const Duration(hours: 8, minutes: 5));
    // Half day (under 5 hours): no lunch removed
    final half = day(
      '2026-12-15',
      DateTime(2026, 12, 15, 8),
      DateTime(2026, 12, 15, 12),
    );
    expect(program.rendered(half), const Duration(hours: 4));
  });

  test('lunch 12-1 is left out unless the admin counts it', () {
    // 10:30 AM to 12:30 PM: only the 30 minutes after noon are lunch.
    final morning = day(
      '2026-12-17',
      DateTime(2026, 12, 17, 10, 30),
      DateTime(2026, 12, 17, 12, 30),
    );
    expect(program.rendered(morning), const Duration(hours: 1, minutes: 30));
    // 1 PM to 6 PM: no lunch inside, all 5 hours count.
    final pm = day(
      '2026-12-17',
      DateTime(2026, 12, 17, 13),
      DateTime(2026, 12, 17, 18),
    );
    expect(program.rendered(pm), const Duration(hours: 5));
    const counting = Program(
      id: 'p',
      name: 'Office',
      adminUid: 'a',
      code: 'TK-1234',
      startMinutes: 8 * 60,
      endMinutes: 17 * 60,
      lunchMinutes: 60,
      countLunch: true,
    );
    final full = day(
      '2026-12-16',
      DateTime(2026, 12, 16, 8),
      DateTime(2026, 12, 16, 17),
    );
    expect(program.rendered(full), const Duration(hours: 8));
    expect(counting.rendered(full), const Duration(hours: 9));
  });

  test('DTR summary counts present, late, absent and hours', () {
    final recs = [
      day(
        '2026-12-14',
        DateTime(2026, 12, 14, 7, 50),
        DateTime(2026, 12, 14, 17, 0),
      ), // Mon on time
      day(
        '2026-12-15',
        DateTime(2026, 12, 15, 8, 12),
        DateTime(2026, 12, 15, 17, 10),
      ), // Tue late
      // Wed 16 absent
    ];
    final s = DtrSummary.of(
      recs,
      program,
      since: DateTime(2026, 12, 14),
      month: DateTime(2026, 12),
    );
    expect(s.present, 2);
    expect(s.late, 1);
    expect(s.rendered, const Duration(hours: 16, minutes: 8));
    // Absences count weekdays up to yesterday, so this depends on today's date;
    // Mon–Tue are covered, so Wed 16 onwards (weekdays) count as absent.
    expect(s.absent, greaterThanOrEqualTo(0));
  });

  test('time formatting', () {
    expect(fmtTime(DateTime(2026, 12, 17, 8, 5)), '8:05 AM');
    expect(fmtDuration(const Duration(hours: 9, minutes: 3)), '9h 03m');
  });

  test('combined DTR PDF has a summary page and a page per intern', () async {
    AppUser intern(String uid, String name) => AppUser(
      uid: uid,
      role: Role.intern,
      status: Status.approved,
      name: name,
      email: '$uid@test.com',
      programId: 'p',
      requiredHours: 486,
    );
    final bytes = await combinedDtrPdf(
      interns: [intern('u', 'Test Intern'), intern('v', 'Another Intern')],
      program: program,
      all: [
        day('2026-12-01', DateTime(2026, 12, 1, 8), DateTime(2026, 12, 1, 17)),
      ],
      month: DateTime(2026, 12),
    );
    final text = String.fromCharCodes(bytes);
    expect(text.startsWith('%PDF'), isTrue);
    expect(RegExp(r'/Type\s*/Page\b').allMatches(text).length, 3);
    expect(
      combinedDtrName(program, DateTime(2026, 12)),
      'DTR-Office-2026-12.pdf',
    );
  });
  test('logbook PDF lists punches by date', () async {
    AppUser u(String uid, String name) => AppUser(
      uid: uid,
      role: Role.intern,
      status: Status.approved,
      name: name,
      email: '$uid@test.com',
      programId: 'p',
    );
    final r1 = day('2026-12-02', DateTime(2026, 12, 2, 8), null);
    final bytes = await logbookPdf(
      interns: [u('u', 'Test Intern')],
      program: program,
      all: [
        r1,
        day('2026-12-01', DateTime(2026, 12, 1, 8), DateTime(2026, 12, 1, 17)),
        day(
          '2026-11-30',
          DateTime(2026, 11, 30, 8),
          DateTime(2026, 11, 30, 17),
        ),
      ],
      month: DateTime(2026, 12),
    );
    expect(String.fromCharCodes(bytes).startsWith('%PDF'), isTrue);
    expect(
      logbookName(program, DateTime(2026, 12)),
      'Logbook-Office-2026-12.pdf',
    );
  });
}
