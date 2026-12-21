import 'package:flutter/material.dart';

/// ClipShot's colour language: calm neutral graphite (dark) and crisp studio
/// paper (light) with a single restrained indigo-violet accent. Exposed via
/// `context.colors` so every widget shares the same surface and hairline scale.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.canvas,
    required this.sidebar,
    required this.surface,
    required this.surfaceAlt,
    required this.stage,
    required this.line,
    required this.lineStrong,
    required this.ink,
    required this.inkMuted,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.success,
    required this.danger,
  });

  final Color canvas; // main workspace background
  final Color sidebar; // tonal sidebar background
  final Color surface; // cards, panels, popovers
  final Color surfaceAlt; // subtle hover fills, controls, inputs
  final Color stage; // behind the screenshot in the editor
  final Color line; // hairline borders & dividers
  final Color lineStrong; // hovered / active hairline borders
  final Color ink; // primary text & strong icons
  final Color inkMuted; // secondary text & quiet icons
  final Color accent;
  final Color accentSoft;
  final Color onAccent;
  final Color success;
  final Color danger;

  static const light = AppColors(
    canvas: Color(0xFFFAFAFB),
    sidebar: Color(0xFFF3F3F5),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF1F1F3),
    stage: Color(0xFFE7E7EB),
    line: Color(0xFFE4E4E7),
    lineStrong: Color(0xFFD0D0D6),
    ink: Color(0xFF18181B),
    inkMuted: Color(0xFF71717A),
    accent: Color(0xFF5642C4),
    accentSoft: Color(0xFFEFECFA),
    onAccent: Color(0xFFFFFFFF),
    success: Color(0xFF1B8E56),
    danger: Color(0xFFD93838),
  );

  static const dark = AppColors(
    canvas: Color(0xFF111113),
    sidebar: Color(0xFF161618),
    surface: Color(0xFF1B1B1E),
    surfaceAlt: Color(0xFF232327),
    stage: Color(0xFF0A0A0B),
    line: Color(0xFF2A2A2E),
    lineStrong: Color(0xFF3C3C42),
    ink: Color(0xFFF2F2F3),
    inkMuted: Color(0xFF8E8E93),
    accent: Color(0xFF6E56CF),
    accentSoft: Color(0xFF231F36),
    onAccent: Color(0xFFFFFFFF),
    success: Color(0xFF30A46C),
    danger: Color(0xFFE5484D),
  );

  @override
  AppColors copyWith({
    Color? canvas,
    Color? sidebar,
    Color? surface,
    Color? surfaceAlt,
    Color? stage,
    Color? line,
    Color? lineStrong,
    Color? ink,
    Color? inkMuted,
    Color? accent,
    Color? accentSoft,
    Color? onAccent,
    Color? success,
    Color? danger,
  }) {
    return AppColors(
      canvas: canvas ?? this.canvas,
      sidebar: sidebar ?? this.sidebar,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      stage: stage ?? this.stage,
      line: line ?? this.line,
      lineStrong: lineStrong ?? this.lineStrong,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      onAccent: onAccent ?? this.onAccent,
      success: success ?? this.success,
      danger: danger ?? this.danger,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      stage: Color.lerp(stage, other.stage, t)!,
      line: Color.lerp(line, other.line, t)!,
      lineStrong: Color.lerp(lineStrong, other.lineStrong, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      success: Color.lerp(success, other.success, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

/// Tight, consistent desktop geometry.
abstract final class Radii {
  static const double card = 10;
  static const double control = 7;
  static const double pill = 999;
}

ThemeData buildAppTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? AppColors.dark : AppColors.light;

  final scheme = ColorScheme.fromSeed(
    seedColor: c.accent,
    brightness: brightness,
  ).copyWith(
    primary: c.accent,
    onPrimary: c.onAccent,
    primaryContainer: c.accentSoft,
    onPrimaryContainer: brightness == Brightness.dark
        ? const Color(0xFFC4B5FD)
        : c.accent,
    surface: c.surface,
    onSurface: c.ink,
    onSurfaceVariant: c.inkMuted,
    outline: c.line,
    outlineVariant: c.line,
    error: c.danger,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.canvas,
    canvasColor: c.canvas,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    visualDensity: VisualDensity.standard,
    extensions: [c],
  );

  final text = base.textTheme
      .apply(bodyColor: c.ink, displayColor: c.ink)
      .copyWith(
        headlineMedium: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.45,
          height: 1.2,
          color: c.ink,
        ),
        headlineSmall: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          height: 1.25,
          color: c.ink,
        ),
        titleLarge: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.15,
          height: 1.3,
          color: c.ink,
        ),
        titleMedium: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.05,
          height: 1.3,
          color: c.ink,
        ),
        bodyLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          height: 1.45,
          color: c.ink,
        ),
        bodyMedium: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          height: 1.45,
          color: c.ink,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          height: 1.35,
          color: c.inkMuted,
        ),
        labelLarge: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: c.ink,
        ),
        labelMedium: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: c.inkMuted,
        ),
      );

  return base.copyWith(
    textTheme: text,
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
        side: BorderSide(color: c.line),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        disabledBackgroundColor: c.surfaceAlt,
        disabledForegroundColor: c.inkMuted,
        elevation: 0,
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.control),
        ),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 13,
          letterSpacing: -0.05,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.ink,
        backgroundColor: c.surface,
        elevation: 0,
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        side: BorderSide(color: c.line),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.control),
        ),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 13,
          letterSpacing: -0.05,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.inkMuted,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.control),
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: c.inkMuted,
        minimumSize: const Size(32, 32),
        padding: const EdgeInsets.all(6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.control),
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      isDense: true,
      hintStyle: TextStyle(color: c.inkMuted, fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: c.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: c.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: c.lineStrong, width: 1.25),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: brightness == Brightness.dark
          ? const Color(0xFF26262B)
          : const Color(0xFF18181B),
      contentTextStyle: const TextStyle(
        color: Color(0xFFF4F4F5),
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      actionTextColor: const Color(0xFFA78BFA),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.control + 1),
        side: BorderSide(
          color: brightness == Brightness.dark
              ? const Color(0xFF3A3A40)
              : Colors.transparent,
        ),
      ),
      width: 380,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card + 2),
        side: BorderSide(color: c.line),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 4,
      shadowColor: const Color(0x33000000),
      textStyle: TextStyle(color: c.ink, fontSize: 13),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.control + 1),
        side: BorderSide(color: c.line),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: brightness == Brightness.dark
            ? const Color(0xFF27272C)
            : const Color(0xFF18181B),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: brightness == Brightness.dark
              ? const Color(0xFF3A3A40)
              : Colors.transparent,
        ),
      ),
      textStyle: const TextStyle(color: Color(0xFFF4F4F5), fontSize: 11.5),
      waitDuration: const Duration(milliseconds: 500),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? Colors.white
            : brightness == Brightness.dark
                ? const Color(0xFFA1A1AA)
                : const Color(0xFFFFFFFF),
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? c.accent
            : brightness == Brightness.dark
                ? const Color(0xFF2E2E33)
                : const Color(0xFFD4D4D8),
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(c.inkMuted.withValues(alpha: 0.28)),
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(6),
    ),
  );
}
