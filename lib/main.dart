import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import 'data/models.dart';
import 'firebase_options.dart';
import 'data/repo.dart';
import 'ui/admin/admin_shell.dart';
import 'ui/auth_screens.dart';
import 'ui/intern/intern_shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android reads android/app/google-services.json; the web version
  // (iPhone Safari, any browser) uses lib/firebase_options.dart.
  await Firebase.initializeApp(options: kIsWeb ? WebFirebaseOptions.web : null);
  runApp(const TkeepingApp());
}

class TkeepingApp extends StatelessWidget {
  const TkeepingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tkeeping',
      debugShowCheckedModeBanner: false,
      theme: TK.theme(),
      home: const AuthGate(),
    );
  }
}

/// Signed out → Welcome. Signed in → Admin app, Intern app, or a waiting
/// screen until the admin approves the intern.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: Repo.instance.authChanges(),
      builder: (context, auth) {
        if (auth.connectionState == ConnectionState.waiting) {
          return const _Loading();
        }
        final user = auth.data;
        if (user == null) return const WelcomeScreen();
        return StreamBuilder<AppUser?>(
          key: ValueKey(user.uid),
          stream: Repo.instance.userStream(user.uid),
          builder: (context, prof) {
            // During registration the profile is written right after sign-up.
            final me = prof.data;
            if (me == null) {
              return prof.hasError
                  ? const _WaitScreen.broken()
                  : const _Loading();
            }
            if (me.programId == null) return const _WaitScreen.broken();
            if (me.role == Role.admin) {
              return AdminShell(key: ValueKey('a${me.uid}'), me: me);
            }
            if (me.role == Role.intern && me.status == Status.approved) {
              return InternShell(key: ValueKey('i${me.uid}'), me: me);
            }
            if (me.role == Role.intern && me.status == Status.declined) {
              return const _WaitScreen.declined();
            }
            if (me.role == Role.intern) return const _WaitScreen.pending();
            return const _WaitScreen.broken();
          },
        );
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

/// Intern waiting for approval, declined, or an account the app can't use.
class _WaitScreen extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String body;
  const _WaitScreen.pending()
    : icon = Icons.hourglass_top_rounded,
      color = TK.amberInk,
      title = 'Waiting for approval',
      body =
          'Your supervisor needs to approve your account before you can time in. '
          'This screen opens the app by itself once you are approved.';
  const _WaitScreen.declined()
    : icon = Icons.block_rounded,
      color = TK.errInk,
      title = 'Request declined',
      body =
          'Your supervisor declined this account. If that is a mistake, ask them to check the invite code you used.';
  const _WaitScreen.broken()
    : icon = Icons.error_outline_rounded,
      color = TK.errInk,
      title = 'Account not set up',
      body =
          'This account was made with an older version of Tkeeping. Log out and register again.';

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, size: 40, color: color),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Text(
              body,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                height: 1.5,
                color: TK.muted,
              ),
            ),
            const SizedBox(height: 28),
            OutlinedButton(
              onPressed: () => Repo.instance.logout(),
              child: const Text('Log out'),
            ),
          ],
        ),
      ),
    ),
  );
}
