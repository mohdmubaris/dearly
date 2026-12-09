import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class Accent {
  const Accent(this.id, this.name, this.primary, this.secondary);

  final String id;
  final String name;
  final Color primary;
  final Color secondary;

  Color get color => primary;
}

const accents = [
  Accent('rose', 'Rose', Color(0xFFE8365D), Color(0xFFFF8F70)),
  Accent('ruby', 'Ruby', Color(0xFFD42F2B), Color(0xFFF2753C)),
  Accent('sunset', 'Sunset', Color(0xFFD4461A), Color(0xFFF6B52F)),
  Accent('pink', 'Pink', Color(0xFFD63F86), Color(0xFFF28BB8)),
  Accent('lilac', 'Lilac', Color(0xFF9562D6), Color(0xFFE39BC9)),
  Accent('violet', 'Violet', Color(0xFF7238C4), Color(0xFFC25BC8)),
  Accent('royal', 'Royal blue', Color(0xFF2C55D8), Color(0xFF8A5CE0)),
];

const _legacy = {'orchid': 'violet', 'ocean': 'royal', 'mint': 'rose', 'berry': 'pink', 'coral': 'rose'};

Accent accentOf(String id) {
  final key = _legacy[id] ?? id;
  return accents.firstWhere((a) => a.id == key, orElse: () => accents.first);
}

class Fonts {
  static bool google = true;

  static TextStyle display({double size = 56, Color? color, double height = 1, FontWeight? weight}) {
    final base = TextStyle(fontSize: size, color: color, height: height, letterSpacing: -0.5, fontWeight: weight);
    return google ? GoogleFonts.instrumentSerif(textStyle: base) : base.copyWith(fontFamily: 'serif');
  }

  static TextStyle round(TextStyle base) => google ? GoogleFonts.poppins(textStyle: base) : base;

  static TextTheme text(TextTheme base) => google ? GoogleFonts.plusJakartaSansTextTheme(base) : base;
}

@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.dark,
    required this.bg,
    required this.surface,
    required this.glass,
    required this.sunken,
    required this.line,
    required this.ink,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.secondary,
    required this.soft,
    required this.onAccent,
    required this.button,
    required this.onButton,
    required this.ok,
    required this.warn,
    required this.bad,
  });

  final bool dark;
  final Color bg;
  final Color surface;
  final Color glass;
  final Color sunken;
  final Color line;
  final Color ink;
  final Color muted;
  final Color faint;
  final Color accent;
  final Color secondary;
  final Color soft;
  final Color onAccent;
  final Color button;
  final Color onButton;
  final Color ok;
  final Color warn;
  final Color bad;

  static Palette of(BuildContext context) => Theme.of(context).extension<Palette>()!;

  Color tintOf(Color color) => Color.lerp(surface, color, dark ? 0.2 : 0.12)!;

  Color get glow => Color.lerp(accent, secondary, 0.62)!;

  LinearGradient get gradient => LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [accent, glow]);

  LinearGradient get wash => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      accent.withValues(alpha: dark ? 0.22 : 0.14),
      secondary.withValues(alpha: dark ? 0.14 : 0.12),
    ],
  );

  Color get tint => accent.withValues(alpha: dark ? 0.18 : 0.11);

  Color get shade => dark ? Colors.black.withValues(alpha: 0.45) : accent.withValues(alpha: 0.16);

  List<BoxShadow> get lift => [BoxShadow(color: shade, blurRadius: 34, offset: const Offset(0, 14), spreadRadius: -12)];

  Color get edge => dark ? Colors.white.withValues(alpha: 0.09) : Color.lerp(Colors.white, accent, 0.1)!;

  Color shift(double degrees, {double? lightness, double? saturation}) {
    final hsl = HSLColor.fromColor(accent);
    var h = (hsl.hue + degrees) % 360;
    if (h < 0) h += 360;
    return hsl.withHue(h).withLightness((lightness ?? hsl.lightness).clamp(0.0, 1.0)).withSaturation((saturation ?? hsl.saturation).clamp(0.0, 1.0)).toColor();
  }

  Color get partnerTone => shift(-70);

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      dark: t < 0.5 ? dark : other.dark,
      bg: mix(bg, other.bg),
      surface: mix(surface, other.surface),
      glass: mix(glass, other.glass),
      sunken: mix(sunken, other.sunken),
      line: mix(line, other.line),
      ink: mix(ink, other.ink),
      muted: mix(muted, other.muted),
      faint: mix(faint, other.faint),
      accent: mix(accent, other.accent),
      secondary: mix(secondary, other.secondary),
      soft: mix(soft, other.soft),
      onAccent: mix(onAccent, other.onAccent),
      button: mix(button, other.button),
      onButton: mix(onButton, other.onButton),
      ok: mix(ok, other.ok),
      warn: mix(warn, other.warn),
      bad: mix(bad, other.bad),
    );
  }
}

extension StyleOf on BuildContext {
  Palette get c => Palette.of(this);
  TextTheme get tt => Theme.of(this).textTheme;
  double get screenWidth => MediaQuery.sizeOf(this).width;
  bool get wide => MediaQuery.sizeOf(this).width >= 900;
}

Palette paletteFor(Accent accent, Brightness brightness) {
  if (brightness == Brightness.dark) {
    final primary = Color.lerp(accent.primary, Colors.white, 0.1)!;
    final surface = Color.lerp(const Color(0xFF1D1519), accent.primary, 0.06)!;
    return Palette(
      dark: true,
      bg: Color.lerp(const Color(0xFF0F0C10), accent.primary, 0.07)!,
      surface: surface,
      glass: Colors.white.withValues(alpha: 0.07),
      sunken: Colors.white.withValues(alpha: 0.06),
      line: Colors.white.withValues(alpha: 0.09),
      ink: const Color(0xFFF7F2F5),
      muted: const Color(0xFFB3A9B5),
      faint: const Color(0xFF776D7A),
      accent: primary,
      secondary: accent.secondary,
      soft: Color.lerp(surface, primary, 0.22)!,
      onAccent: Colors.white,
      button: primary,
      onButton: Colors.white,
      ok: const Color(0xFF34C58D),
      warn: const Color(0xFFFFA940),
      bad: const Color(0xFFFF6369),
    );
  }
  const surface = Colors.white;
  return Palette(
    dark: false,
    bg: Color.lerp(Colors.white, accent.primary, 0.05)!,
    surface: surface,
    glass: Colors.white.withValues(alpha: 0.68),
    sunken: const Color(0xFF1F1A1D).withValues(alpha: 0.05),
    line: const Color(0xFF1F1A1D).withValues(alpha: 0.09),
    ink: const Color(0xFF1F1A1D),
    muted: const Color(0xFF6B636D),
    faint: const Color(0xFFA39CA6),
    accent: accent.primary,
    secondary: accent.secondary,
    soft: Color.lerp(surface, accent.primary, 0.12)!,
    onAccent: Colors.white,
    button: accent.primary,
    onButton: Colors.white,
    ok: const Color(0xFF17A673),
    warn: const Color(0xFFB7740A),
    bad: const Color(0xFFE5484D),
  );
}

ThemeData buildTheme(Accent accent, Brightness brightness) {
  final c = paletteFor(accent, brightness);
  final dark = c.dark;
  final scheme = ColorScheme.fromSeed(seedColor: accent.primary, brightness: brightness).copyWith(
    primary: c.accent,
    onPrimary: c.onAccent,
    secondary: c.secondary,
    onSecondary: c.onAccent,
    surface: c.surface,
    onSurface: c.ink,
    surfaceContainerHighest: c.sunken,
    surfaceContainerHigh: c.surface,
    surfaceContainer: c.surface,
    surfaceContainerLow: c.surface,
    outline: c.line,
    outlineVariant: c.line,
    error: c.bad,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    splashFactory: InkSparkle.splashFactory,
    extensions: [c],
  );

  final text = Fonts.text(base.textTheme).apply(bodyColor: c.ink, displayColor: c.ink);
  final radius12 = BorderRadius.circular(12);
  final radius14 = BorderRadius.circular(18);
  final radius22 = BorderRadius.circular(22);
  final tooltipBg = dark ? const Color(0xFF2B222A) : const Color(0xFF241D22);

  return base.copyWith(
    textTheme: text.copyWith(
      headlineLarge: text.headlineLarge?.copyWith(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.9, height: 1.12),
      headlineMedium: text.headlineMedium?.copyWith(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.7, height: 1.15),
      headlineSmall: text.headlineSmall?.copyWith(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5, height: 1.2),
      titleLarge: text.titleLarge?.copyWith(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.3),
      titleMedium: text.titleMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.2),
      titleSmall: text.titleSmall?.copyWith(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.1),
      bodyLarge: text.bodyLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w500, height: 1.45),
      bodyMedium: text.bodyMedium?.copyWith(fontSize: 14.5, fontWeight: FontWeight.w500, height: 1.45),
      bodySmall: text.bodySmall?.copyWith(fontSize: 12.5, fontWeight: FontWeight.w500, color: c.muted, height: 1.4),
      labelLarge: text.labelLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
      labelMedium: text.labelMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
      labelSmall: text.labelSmall?.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.2),
    ),
    iconTheme: IconThemeData(color: c.ink, size: 22),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? Colors.white.withValues(alpha: 0.06) : Colors.white.withValues(alpha: 0.8),
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: radius14,
        borderSide: BorderSide(color: c.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius14,
        borderSide: BorderSide(color: c.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius14,
        borderSide: BorderSide(color: c.accent, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: radius14,
        borderSide: BorderSide(color: c.bad),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: radius14,
        borderSide: BorderSide(color: c.bad, width: 1.6),
      ),
      hintStyle: TextStyle(color: c.faint, fontWeight: FontWeight.w500),
      labelStyle: TextStyle(color: c.muted, fontWeight: FontWeight.w600),
      floatingLabelStyle: TextStyle(color: c.accent, fontWeight: FontWeight.w700),
      errorStyle: TextStyle(color: c.bad, fontWeight: FontWeight.w600),
      prefixIconColor: c.muted,
      suffixIconColor: c.muted,
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.accent, selectionColor: c.accent.withValues(alpha: 0.25), selectionHandleColor: c.accent),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: tooltipBg,
      elevation: 0,
      contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
      actionTextColor: Color.lerp(c.accent, Colors.white, 0.45),
      shape: RoundedRectangleBorder(borderRadius: radius14),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: radius22),
      titleTextStyle: text.titleLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w800, color: c.ink),
      contentTextStyle: text.bodyMedium?.copyWith(color: c.muted, fontSize: 14.5, height: 1.45),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: radius22),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: radius22),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) {
        final faded = s.contains(WidgetState.disabled);
        if (s.contains(WidgetState.selected)) return c.accent.withValues(alpha: faded ? 0.4 : 1);
        return dark ? const Color(0xFF3A3940) : const Color(0xFFDAD6D1);
      }),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      side: BorderSide(color: c.faint, width: 1.6),
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.accent : Colors.transparent),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.accent,
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
        shape: RoundedRectangleBorder(borderRadius: radius12),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: tooltipBg, borderRadius: BorderRadius.circular(8)),
      textStyle: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius14,
        side: BorderSide(color: c.line),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent, linearTrackColor: c.sunken, circularTrackColor: c.sunken),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.transparent, surfaceTintColor: Colors.transparent),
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
