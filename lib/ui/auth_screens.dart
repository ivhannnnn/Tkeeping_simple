import 'package:material_ui/material_ui.dart';

import '../data/repo.dart';
import 'theme.dart';

// ------------------------------------------------------------------ Welcome

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TK.navy,
      body: SafeArea(
        // Fills the screen on phones; scrolls on short screens instead of overflowing.
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(child: _body(context)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    const creamDim = Color(0xFFE9DFBF);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The logo already says TKEEPING / KEEP THE TIME TRACKED and sits
          // on the same navy, so it blends into the screen.
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Image.asset(
                  'assets/branding/tkeeping_logo.png',
                  fit: BoxFit.contain,
                  semanticLabel:
                      'Tkeeping. Keep the time tracked. Bisuans 2026',
                ),
              ),
            ),
          ),
          const Text(
            'The OJT daily time record. Interns time in and out with one tap; '
            'supervisors see attendance and hours as they happen.',
            textAlign: TextAlign.center,
            style: TextStyle(color: creamDim, fontSize: 15, height: 1.5),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              for (final (icon, text) in const [
                (Icons.touch_app_outlined, '2 taps\na day'),
                (Icons.picture_as_pdf_outlined, 'DTR as\nPDF'),
                (Icons.donut_large_outlined, 'OJT hours\ntracked'),
              ])
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: TK.navy2,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: TK.navyLine),
                        ),
                        child: Icon(icon, size: 22, color: TK.cream),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: creamDim,
                          fontSize: 12.5,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 28),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: TK.cream,
              foregroundColor: TK.navy,
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RegisterScreen()),
            ),
            child: const Text('Get started'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: TK.cream,
              minimumSize: const Size.fromHeight(52),
              side: const BorderSide(color: TK.navyLine, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            ),
            child: const Text(
              'I already have an account',
              style: TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ Shared form bits

class _FormPage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;
  const _FormPage({required this.title, this.subtitle, required this.children});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: TK.bg,
    appBar: AppBar(
      backgroundColor: TK.bg,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        children: [
          const Row(
            children: [
              TkLogo(size: 40, radius: 10),
              SizedBox(width: 10),
              Text(
                'Tkeeping',
                style: TextStyle(
                  fontFamily: TK.serif,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: TK.navy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: const TextStyle(
              fontFamily: TK.serif,
              fontSize: 30,
              fontWeight: FontWeight.w700,
              height: 1.15,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(
              subtitle!,
              style: const TextStyle(
                fontSize: 15,
                height: 1.5,
                color: TK.muted,
              ),
            ),
          ],
          const SizedBox(height: 22),
          ...children,
        ],
      ),
    ),
  );
}

class _Field extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboard;
  final List<String>? autofill;
  final TextCapitalization caps;
  const _Field(
    this.label,
    this.controller, {
    this.hint,
    this.obscure = false,
    this.keyboard,
    this.autofill,
    this.caps = TextCapitalization.none,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: TK.ink2,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboard,
          autofillHints: autofill,
          textCapitalization: caps,
          decoration: InputDecoration(hintText: hint),
        ),
      ],
    ),
  );
}

Widget _busyLabel(bool busy, String text) => busy
    ? const SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
      )
    : Text(text);

// ------------------------------------------------------------------ Log in

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pw = TextEditingController();
  String? _err;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_email.text.trim().isEmpty || _pw.text.isEmpty) {
      setState(() => _err = 'Enter your email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await Repo.instance.login(_email.text, _pw.text);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) setState(() => _err = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _FormPage(
      title: 'Welcome back',
      subtitle: 'Interns and admins log in here. The app opens the right screens for you.',
      children: [
        AutofillGroup(
          child: Column(
            children: [
              _Field(
                'Email',
                _email,
                hint: 'you@email.com',
                keyboard: TextInputType.emailAddress,
                autofill: const [AutofillHints.email],
              ),
              _Field(
                'Password',
                _pw,
                hint: 'Enter your password',
                obscure: true,
                autofill: const [AutofillHints.password],
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ForgotScreen()),
            ),
            child: const Text('Forgot password?'),
          ),
        ),
        if (_err != null) ...[TkMessage(_err!), const SizedBox(height: 12)],
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busyLabel(_busy, 'Log in'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const RegisterScreen()),
          ),
          child: const Text('New here? Create an account'),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ Register

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  bool _intern = true;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  // Intern
  final _school = TextEditingController();
  final _course = TextEditingController();
  final _hours = TextEditingController();
  final _code = TextEditingController();
  // Admin
  final _company = TextEditingController();
  final _position = TextEditingController();
  TimeOfDay _start = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 17, minute: 0);

  String? _err;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [
      _name,
      _email,
      _pw,
      _pw2,
      _school,
      _course,
      _hours,
      _code,
      _company,
      _position,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validate() {
    bool empty(TextEditingController c) => c.text.trim().isEmpty;
    final common = [_name, _email, _pw];
    final extra = _intern
        ? [_school, _course, _hours, _code]
        : [_company, _position];
    if ([...common, ...extra].any(empty)) return 'Please fill in every field.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())) {
      return 'Enter a valid email address.';
    }
    if (_intern) {
      final h = int.tryParse(_hours.text.trim());
      if (h == null || h < 1 || h > 2000) {
        return 'Required hours must be a number, like 486.';
      }
    } else if (_end.hour * 60 + _end.minute <=
        _start.hour * 60 + _start.minute) {
      return 'Work must end after it starts.';
    }
    if (_pw.text.length < 8) return 'Password needs at least 8 characters.';
    if (_pw.text != _pw2.text) return 'The two passwords do not match.';
    return null;
  }

  Future<void> _submit() async {
    final v = _validate();
    if (v != null) {
      setState(() => _err = v);
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      if (_intern) {
        await Repo.instance.registerIntern(
          name: _name.text,
          email: _email.text,
          password: _pw.text,
          school: _school.text,
          course: _course.text,
          requiredHours: int.parse(_hours.text.trim()),
          inviteCode: _code.text,
        );
      } else {
        await Repo.instance.registerAdmin(
          name: _name.text,
          email: _email.text,
          password: _pw.text,
          company: _company.text,
          position: _position.text,
          startMinutes: _start.hour * 60 + _start.minute,
          endMinutes: _end.hour * 60 + _end.minute,
        );
      }
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) setState(() => _err = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _roleCard(bool intern, IconData icon, String title, String sub) {
    final selected = _intern == intern;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? TK.creamSoft : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: selected ? TK.navy : TK.field,
              width: selected ? 2 : 1.5,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() {
              _intern = intern;
              _err = null;
            }),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: TK.navy),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sub,
                    style: const TextStyle(
                      fontSize: 12,
                      color: TK.muted,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _timeField(
    String label,
    TimeOfDay value,
    ValueChanged<TimeOfDay> onPick,
  ) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: TK.ink2,
          ),
        ),
        const SizedBox(height: 6),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            backgroundColor: Colors.white,
            foregroundColor: TK.ink,
            alignment: Alignment.centerLeft,
          ),
          onPressed: () async {
            final t = await showTimePicker(
              context: context,
              initialTime: value,
            );
            if (t != null) onPick(t);
          },
          child: Text(value.format(context)),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return _FormPage(
      title: 'Create your account',
      subtitle: 'Choose who you are. Interns time in and out; admins manage the interns.',
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _roleCard(
                true,
                Icons.school_outlined,
                'Intern',
                'OJT trainee who times in and out',
              ),
              const SizedBox(width: 10),
              _roleCard(
                false,
                Icons.verified_user_outlined,
                'Admin',
                'Supervisor who manages interns',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _Field(
          'Full name',
          _name,
          hint: 'First and last name',
          autofill: const [AutofillHints.name],
          caps: TextCapitalization.words,
        ),
        if (_intern) ...[
          _Field(
            'School',
            _school,
            hint: 'Your university or college',
            caps: TextCapitalization.words,
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Field(
                  'Course',
                  _course,
                  hint: 'e.g. BSIT',
                  caps: TextCapitalization.characters,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Field(
                  'Required hours',
                  _hours,
                  hint: 'e.g. 486',
                  keyboard: TextInputType.number,
                ),
              ),
            ],
          ),
          _Field(
            'Invite code from your supervisor',
            _code,
            hint: 'TK-0000',
            caps: TextCapitalization.characters,
          ),
        ] else ...[
          _Field(
            'Company or office',
            _company,
            hint: 'Where the interns train',
            caps: TextCapitalization.words,
          ),
          _Field(
            'Position',
            _position,
            hint: 'e.g. OJT Supervisor',
            caps: TextCapitalization.words,
          ),
          Row(
            children: [
              _timeField(
                'Work starts',
                _start,
                (t) => setState(() => _start = t),
              ),
              const SizedBox(width: 12),
              _timeField('Work ends', _end, (t) => setState(() => _end = t)),
            ],
          ),
          const SizedBox(height: 14),
        ],
        _Field(
          'Email',
          _email,
          hint: 'you@email.com',
          keyboard: TextInputType.emailAddress,
          autofill: const [AutofillHints.email],
        ),
        _Field(
          'Password',
          _pw,
          hint: '8+ characters',
          obscure: true,
          autofill: const [AutofillHints.newPassword],
        ),
        _Field('Confirm password', _pw2, hint: 'Repeat it', obscure: true),
        TkMessage(
          _intern
              ? 'Your supervisor approves your account before you can time in.'
              : 'After you sign up you get an invite code to share with your interns. You approve each one before they can time in.',
          error: false,
        ),
        const SizedBox(height: 14),
        if (_err != null) ...[TkMessage(_err!), const SizedBox(height: 12)],
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busyLabel(
            _busy,
            _intern ? 'Create intern account' : 'Create admin account',
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const LoginScreen()),
          ),
          child: const Text('Already registered? Log in'),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ Forgot password

class ForgotScreen extends StatefulWidget {
  const ForgotScreen({super.key});
  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> {
  final _email = TextEditingController();
  String? _err;
  String? _ok;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_email.text.contains('@')) {
      setState(() => _err = 'Enter the email you registered with.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await Repo.instance.resetPassword(_email.text);
      if (mounted) {
        setState(
          () => _ok =
              'If ${_email.text.trim()} is registered, a reset link is on its way.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => _err = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _FormPage(
      title: 'Reset password',
      subtitle: 'Enter the email you registered with. We will send you a link to set a new password.',
      children: [
        _Field(
          'Email',
          _email,
          hint: 'you@email.com',
          keyboard: TextInputType.emailAddress,
        ),
        if (_err != null) ...[TkMessage(_err!), const SizedBox(height: 12)],
        if (_ok != null) ...[
          TkMessage(_ok!, error: false),
          const SizedBox(height: 12),
        ],
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busyLabel(_busy, 'Send reset link'),
        ),
      ],
    );
  }
}
