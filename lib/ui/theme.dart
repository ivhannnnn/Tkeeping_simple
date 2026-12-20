import 'package:material_ui/material_ui.dart';

/// Tkeeping colours, from the TKEEPING logo (navy + cream) plus the
/// Time In (teal) and Time Out (orange) colours.
class TK {
  // Brand
  static const navy = Color(0xFF2E3A73); // logo background
  static const navy2 = Color(0xFF3B4884); // boxes on navy
  static const navyLine = Color(0xFF4A5791); // dividers on navy
  static const navyInk = Color(0xFF1F2852); // pressed / darker navy
  static const cream = Color(0xFFFFF0C4); // logo lettering
  static const creamSoft = Color(0xFFFBF6E6);
  static const onNavyMuted = Color(0xFFD9D6C9); // secondary text on navy
  static const serif = 'serif'; // built-in Noto Serif, echoes the logo type
  // Punches and states
  static const teal = Color(0xFF0F766E); // Time In
  static const tealSoft = Color(0xFFCCFBF1);
  static const tealInk = Color(0xFF115E59);
  static const orange = Color(0xFFC2410C); // Time Out
  static const orangeSoft = Color(0xFFFFEDD5);
  static const amberSoft = Color(0xFFFEF3C7);
  static const amberInk = Color(0xFF92400E);
  // Neutrals
  static const bg = Color(0xFFF5F3EC);
  static const line = Color(0xFFE5E2D8);
  static const field = Color(0xFFC9C6BB);
  static const ink = Color(0xFF14183A);
  static const ink2 = Color(0xFF333A5C);
  static const muted = Color(0xFF555B75);
  static const errBg = Color(0xFFFEE2E2);
  static const errInk = Color(0xFF991B1B);

  static ThemeData theme() {
    final base = ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: navy,
        primary: navy,
        secondary: teal,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: bg,
      useMaterial3: true,
    );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: field, width: 1.5),
    );
    const serifTitle = TextStyle(
      fontFamily: serif,
      fontWeight: FontWeight.w700,
      color: ink,
    );
    return base
        .copyWith(
          textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
          appBarTheme: const AppBarTheme(
            titleTextStyle: TextStyle(
              fontFamily: serif,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
          dialogTheme: const DialogThemeData(
            titleTextStyle: TextStyle(
              fontFamily: serif,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
          snackBarTheme: const SnackBarThemeData(
            backgroundColor: navy,
            contentTextStyle: TextStyle(color: cream),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: border,
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: const BorderSide(color: navy, width: 2),
            ),
            labelStyle: const TextStyle(color: muted),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: navy,
              foregroundColor: cream,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              foregroundColor: navy,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              side: const BorderSide(color: field, width: 1.5),
              textStyle: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(foregroundColor: navy),
          ),
          navigationBarTheme: NavigationBarThemeData(
            backgroundColor: Colors.white,
            indicatorColor: cream,
            iconTheme: WidgetStateProperty.resolveWith(
              (s) => IconThemeData(
                color: s.contains(WidgetState.selected) ? navy : muted,
              ),
            ),
            labelTextStyle: WidgetStateProperty.resolveWith(
              (s) => TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: s.contains(WidgetState.selected) ? navy : muted,
              ),
            ),
          ),
          chipTheme: base.chipTheme.copyWith(
            side: const BorderSide(color: field),
          ),
          progressIndicatorTheme: const ProgressIndicatorThemeData(color: navy),
          extensions: const [],
        )
        .copyWith(
          textTheme: base.textTheme
              .apply(bodyColor: ink, displayColor: ink)
              .copyWith(
                headlineLarge: serifTitle,
                headlineMedium: serifTitle,
                headlineSmall: serifTitle,
              ),
        );
  }
}

/// The TKEEPING logo picture (assets/branding/tkeeping_logo.png).
class TkLogo extends StatelessWidget {
  final double size;
  final double radius;
  const TkLogo({super.key, this.size = 44, this.radius = 12});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: Image.asset(
      'assets/branding/tkeeping_logo.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
      semanticLabel: 'Tkeeping logo',
    ),
  );
}

/// White rounded card used on every app screen.
class TkCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  const TkCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(20),
    ),
    child: child,
  );
}

class TkTitle extends StatelessWidget {
  final String text;
  const TkTitle(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
  );
}

/// Red or teal message box under a form.
class TkMessage extends StatelessWidget {
  final String text;
  final bool error;
  const TkMessage(this.text, {super.key, this.error = true});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: error ? TK.errBg : TK.tealSoft,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      text,
      style: TextStyle(color: error ? TK.errInk : TK.tealInk, fontSize: 14),
    ),
  );
}

/// Small coloured status chip.
class TkPill extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  const TkPill(this.text, {super.key, required this.bg, required this.fg});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

String fmtTime(DateTime? d) {
  if (d == null) return '--:--';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

String fmtDuration(Duration d) {
  final m = d.inMinutes < 0 ? 0 : d.inMinutes;
  return '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}m';
}
