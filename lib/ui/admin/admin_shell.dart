import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/repo.dart';
import '../common.dart';
import '../theme.dart';
import 'admin_interns.dart';
import 'admin_today.dart';

/// Admin: Today · Interns · Profile. Loads the program, its interns and
/// their punches once and hands them to each tab.
class AdminShell extends StatefulWidget {
  final AppUser me;
  const AdminShell({super.key, required this.me});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _tab = 0;
  late final String _pid = widget.me.programId!;
  late final Stream<Program?> _program = Repo.instance.program(_pid);
  late final Stream<List<AppUser>> _interns = Repo.instance.interns(_pid);
  late final Stream<List<DayRecord>> _all = Repo.instance.programAll(_pid);

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    return StreamBuilder<Program?>(
      stream: _program,
      builder: (context, ps) => StreamBuilder<List<AppUser>>(
        stream: _interns,
        builder: (context, isnap) => StreamBuilder<List<DayRecord>>(
          stream: _all,
          builder: (context, asnap) {
            final p = ps.data;
            final interns = isnap.data ?? const <AppUser>[];
            final all = asnap.data ?? const <DayRecord>[];
            final pending = interns
                .where((u) => u.status == Status.pending)
                .length;
            Widget body;
            if (p == null || !isnap.hasData) {
              body = isnap.hasError || ps.hasError
                  ? const Padding(
                      padding: EdgeInsets.all(18),
                      child: TkMessage(
                        'Could not load your program. Check the Firestore rules.',
                      ),
                    )
                  : const Center(child: CircularProgressIndicator());
            } else {
              body = IndexedStack(
                index: _tab,
                children: [
                  AdminTodayScreen(
                    program: p,
                    interns: interns,
                    all: all,
                    openInterns: () => setState(() => _tab = 1),
                  ),
                  AdminInternsScreen(program: p, interns: interns, all: all),
                  ProfileTab(me: me, program: p),
                ],
              );
            }
            return Scaffold(
              appBar: AppBar(
                backgroundColor: TK.bg,
                scrolledUnderElevation: 0,
                toolbarHeight: 72,
                titleSpacing: 18,
                title: UserHeader(me: me, subtitle: p?.name ?? me.company),
              ),
              body: body,
              bottomNavigationBar: NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: (i) => setState(() => _tab = i),
                backgroundColor: Colors.white,
                indicatorColor: TK.cream,
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.schedule_outlined),
                    selectedIcon: Icon(Icons.schedule),
                    label: 'Today',
                  ),
                  NavigationDestination(
                    icon: Badge(
                      isLabelVisible: pending > 0,
                      label: Text('$pending'),
                      child: const Icon(Icons.groups_outlined),
                    ),
                    selectedIcon: Badge(
                      isLabelVisible: pending > 0,
                      label: Text('$pending'),
                      child: const Icon(Icons.groups),
                    ),
                    label: 'Interns',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person),
                    label: 'Profile',
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
