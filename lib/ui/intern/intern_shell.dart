import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/repo.dart';
import '../common.dart';
import '../theme.dart';
import 'my_dtr_screen.dart';
import 'today_screen.dart';

/// Approved intern: Today · My DTR · Profile.
class InternShell extends StatefulWidget {
  final AppUser me;
  const InternShell({super.key, required this.me});

  @override
  State<InternShell> createState() => _InternShellState();
}

class _InternShellState extends State<InternShell> {
  int _tab = 0;
  late final Stream<Program?> _program = Repo.instance.program(
    widget.me.programId!,
  );
  late final Stream<List<DayRecord>> _records = Repo.instance.myRecords(
    widget.me.uid,
  );

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    return StreamBuilder<Program?>(
      stream: _program,
      builder: (context, ps) {
        final p = ps.data;
        return Scaffold(
          appBar: AppBar(
            backgroundColor: TK.bg,
            scrolledUnderElevation: 0,
            toolbarHeight: 72,
            titleSpacing: 18,
            title: UserHeader(me: me, subtitle: p?.name ?? 'Intern'),
          ),
          body: p == null
              ? const Center(child: CircularProgressIndicator())
              : StreamBuilder<List<DayRecord>>(
                  stream: _records,
                  builder: (context, rs) {
                    final records = rs.data ?? const <DayRecord>[];
                    return IndexedStack(
                      index: _tab,
                      children: [
                        TodayScreen(me: me, program: p, records: records),
                        MyDtrScreen(
                          me: me,
                          program: p,
                          records: records,
                          loading: !rs.hasData,
                        ),
                        ProfileTab(me: me, program: p),
                      ],
                    );
                  },
                ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            backgroundColor: Colors.white,
            indicatorColor: TK.cream,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.schedule_outlined),
                selectedIcon: Icon(Icons.schedule),
                label: 'Today',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month),
                label: 'My DTR',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profile',
              ),
            ],
          ),
        );
      },
    );
  }
}
