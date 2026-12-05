import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class Accent {
  const Accent(this.id, this.name, this.primary, this.secondary);

  final String id;
  final String name;
  final Color primary;
  final Color secondary;
}

const accents = [
  Accent('rose', 'Rose', Color(0xFFE8365D), Color(0xFFFF8F70)),
  Accent('sunset', 'Sunset', Color(0xFFF2622E), Color(0xFFFFB23F)),
  Accent('orchid', 'Orchid', Color(0xFF8B5CF6), Color(0xFFD46BE8)),
  Accent('ocean', 'Ocean', Color(0xFF2F7BF6), Color(0xFF29C5E6)),
  Accent('mint', 'Mint', Color(0xFF0FA37F), Color(0xFF6EDC9A)),
  Accent('berry', 'Berry', Color(0xFFB4307C), Color(0xFFF06BA8)),
];

Accent accentOf(String id) => accents.firstWhere((a) => a.id == id, orElse: () => accents.first);

class Fonts {
  static bool google = true;

  static TextStyle display({double size = 56, Color? color, double height = 1}) {
    final base = TextStyle(fontSize: size, color: color, height: height, letterSpacing: -0.5);
    return google ? GoogleFonts.instrumentSerif(textStyle: base) : base.copyWith(fontFamily: 'serif');
  }

  static TextTheme text(TextTheme base) => google ? GoogleFonts.plusJakartaSansTextTheme(base) : base;
}

@immutable
class Dearly extends ThemeExtension<Dearly> {
  const Dearly({
    required this.dark,
    required this.bg,
    required this.bg2,
    required this.ink,
    required this.muted,
    required this.faint,
    required this.glass,
    required this.glassStrong,
    required this.stroke,
    required this.line,
    required this.field,
    required this.primary,
    required this.secondary,
    required this.ok,
    required this.warn,
    required this.bad,
  });

  final bool dark;
  final Color bg;
  final Color bg2;
  final Color ink;
  final Color muted;
  final Color faint;
  final Color glass;
  final Color glassStrong;
  final Color stroke;
  final Color line;
  final Color field;
  final Color primary;
  final Color secondary;
  final Color ok;
  final Color warn;
  final Color bad;

  static Dearly of(BuildContext context) => Theme.of(context).extension<Dearly>()!;

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, Color.lerp(primary, secondary, 0.62)!],
  );

  LinearGradient get wash => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary.withValues(alpha: dark ? 0.22 : 0.14), secondary.withValues(alpha: dark ? 0.14 : 0.12)],
  );

  Color get tint => primary.withValues(alpha: dark ? 0.18 : 0.11);

  Color get shadowColor => dark ? Colors.black.withValues(alpha: 0.5) : primary.withValues(alpha: 0.2);

  List<BoxShadow> get shadow => [
    BoxShadow(color: shadowColor, blurRadius: 36, offset: const Offset(0, 16), spreadRadius: -12),
  ];

  @override
  Dearly copyWith() => this;

  @override
  Dearly lerp(Dearly? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Dearly(
      dark: t < 0.5 ? dark : other.dark,
      bg: mix(bg, other.bg),
      bg2: mix(bg2, other.bg2),
      ink: mix(ink, other.ink),
      muted: mix(muted, other.muted),
      faint: mix(faint, other.faint),
      glass: mix(glass, other.glass),
      glassStrong: mix(glassStrong, other.glassStrong),
      stroke: mix(stroke, other.stroke),
      line: mix(line, other.line),
      field: mix(field, other.field),
      primary: mix(primary, other.primary),
      secondary: mix(secondary, other.secondary),
      ok: mix(ok, other.ok),
      warn: mix(warn, other.warn),
      bad: mix(bad, other.bad),
    );
  }
}

extension DearlyContext on BuildContext {
  Dearly get d => Dearly.of(this);
  TextTheme get tt => Theme.of(this).textTheme;
  double get screenWidth => MediaQuery.sizeOf(this).width;
  bool get wide => MediaQuery.sizeOf(this).width >= 900;
}

ThemeData buildTheme(Accent accent, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final primary = dark ? Color.lerp(accent.primary, Colors.white, 0.1)! : accent.primary;
  final d = dark
      ? Dearly(
          dark: true,
          bg: Color.lerp(const Color(0xFF0F0C10), accent.primary, 0.07)!,
          bg2: const Color(0xFF1A1319),
          ink: const Color(0xFFF7F2F5),
          muted: const Color(0xFFAEA4B0),
          faint: const Color(0xFF736A76),
          glass: Colors.white.withValues(alpha: 0.07),
          glassStrong: const Color(0xFF1C151B).withValues(alpha: 0.9),
          stroke: Colors.white.withValues(alpha: 0.12),
          line: Colors.white.withValues(alpha: 0.09),
          field: Colors.white.withValues(alpha: 0.07),
          primary: primary,
          secondary: accent.secondary,
          ok: const Color(0xFF34C58D),
          warn: const Color(0xFFFFA940),
          bad: const Color(0xFFFF6369),
        )
      : Dearly(
          dark: false,
          bg: Color.lerp(Colors.white, accent.primary, 0.05)!,
          bg2: Colors.white,
          ink: const Color(0xFF1F1A1D),
          muted: const Color(0xFF6E6670),
          faint: const Color(0xFFA39CA6),
          glass: Colors.white.withValues(alpha: 0.68),
          glassStrong: Colors.white.withValues(alpha: 0.93),
          stroke: Colors.white.withValues(alpha: 0.95),
          line: const Color(0xFF1F1A1D).withValues(alpha: 0.09),
          field: Colors.white.withValues(alpha: 0.78),
          primary: primary,
          secondary: accent.secondary,
          ok: const Color(0xFF17A673),
          warn: const Color(0xFFE58A00),
          bad: const Color(0xFFE5484D),
        );

  final scheme = ColorScheme.fromSeed(seedColor: accent.primary, brightness: brightness).copyWith(
    primary: primary,
    onPrimary: Colors.white,
    secondary: accent.secondary,
    surface: d.bg2,
    onSurface: d.ink,
    surfaceContainerHighest: d.field,
    outlineVariant: d.line,
    error: d.bad,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: d.bg,
    canvasColor: d.bg,
    splashFactory: InkSparkle.splashFactory,
    extensions: [d],
  );

  final text = Fonts.text(base.textTheme).apply(bodyColor: d.ink, displayColor: d.ink);
  const tight = -0.3;

  return base.copyWith(
    textTheme: text.copyWith(
      headlineLarge: text.headlineLarge?.copyWith(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.9, height: 1.12),
      headlineMedium: text.headlineMedium?.copyWith(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.7, height: 1.15),
      headlineSmall: text.headlineSmall?.copyWith(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5, height: 1.2),
      titleLarge: text.titleLarge?.copyWith(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: tight),
      titleMedium: text.titleMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.2),
      titleSmall: text.titleSmall?.copyWith(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.1),
      bodyLarge: text.bodyLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w500, height: 1.45),
      bodyMedium: text.bodyMedium?.copyWith(fontSize: 14.5, fontWeight: FontWeight.w500, height: 1.45),
      bodySmall: text.bodySmall?.copyWith(fontSize: 12.5, fontWeight: FontWeight.w500, color: d.muted, height: 1.4),
      labelLarge: text.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
      labelMedium: text.labelMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
      labelSmall: text.labelSmall?.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.2),
    ),
    iconTheme: IconThemeData(color: d.ink, size: 22),
    dividerTheme: DividerThemeData(color: d.line, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: d.field,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: d.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: d.line)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: d.bad)),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: d.bad, width: 1.6),
      ),
      hintStyle: TextStyle(color: d.faint, fontWeight: FontWeight.w500),
      labelStyle: TextStyle(color: d.muted, fontWeight: FontWeight.w600),
      floatingLabelStyle: TextStyle(color: primary, fontWeight: FontWeight.w700),
      prefixIconColor: d.muted,
      suffixIconColor: d.muted,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: primary,
      selectionColor: primary.withValues(alpha: 0.25),
      selectionHandleColor: primary,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF2B222A) : const Color(0xFF241D22),
      contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
      actionTextColor: Color.lerp(accent.primary, Colors.white, 0.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: d.bg2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: text.titleLarge?.copyWith(fontSize: 19, fontWeight: FontWeight.w800, color: d.ink),
      contentTextStyle: text.bodyMedium?.copyWith(color: d.muted, fontSize: 14.5, height: 1.45),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: d.bg2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: d.bg2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) {
        final faded = s.contains(WidgetState.disabled);
        if (s.contains(WidgetState.selected)) return primary.withValues(alpha: faded ? 0.4 : 1);
        return d.ink.withValues(alpha: faded ? 0.08 : 0.2);
      }),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary,
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF2B222A) : const Color(0xFF241D22),
        borderRadius: BorderRadius.circular(10),
      ),
      textStyle: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: d.bg2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: primary, linearTrackColor: d.line),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      },
    ),
  );
}
