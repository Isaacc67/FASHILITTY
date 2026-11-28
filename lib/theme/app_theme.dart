import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const forest = Color(0xFF173F09);
  static const lime = Color(0xFF9BE866);
  static const field = Color(0xFFF2F4F1);
  static const outline = Color(0xFFD9DED4);
  static const muted = Color(0xFF667261);
  static const background = Color(0xFFFFFFFF);
}

abstract final class AppTheme {
  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final primary = isDark ? const Color(0xFFA8ED79) : AppColors.forest;
    final surface = isDark ? const Color(0xFF11160F) : AppColors.background;
    final field = isDark ? const Color(0xFF1C2419) : AppColors.field;
    final outline = isDark ? const Color(0xFF53604D) : AppColors.outline;
    final onSurface = isDark
        ? const Color(0xFFF2F6EF)
        : const Color(0xFF111111);
    final muted = isDark ? const Color(0xFFB8C3B3) : AppColors.muted;

    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.forest,
          brightness: brightness,
        ).copyWith(
          primary: primary,
          onPrimary: isDark ? AppColors.forest : Colors.white,
          secondary: AppColors.lime,
          onSecondary: AppColors.forest,
          surface: surface,
          onSurface: onSurface,
          outline: outline,
          primaryContainer: isDark
              ? const Color(0xFF2B4322)
              : const Color(0xFFE4F5DA),
          onPrimaryContainer: onSurface,
        );

    return ThemeData(
      colorScheme: colorScheme,
      brightness: brightness,
      useMaterial3: true,
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      dialogTheme: DialogThemeData(backgroundColor: surface),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: surface),
      fontFamily: 'Arial',
      textTheme: TextTheme(
        displaySmall: TextStyle(
          color: onSurface,
          fontSize: 30,
          height: 1.05,
          fontWeight: FontWeight.w400,
        ),
        headlineMedium: TextStyle(
          color: primary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: TextStyle(
          color: primary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        bodyLarge: TextStyle(color: onSurface, fontSize: 15, height: 1.45),
        bodyMedium: TextStyle(color: muted, fontSize: 15, height: 1.45),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: field,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        hintStyle: TextStyle(color: muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFFFB4AB)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFFFB4AB), width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.lime,
          foregroundColor: AppColors.forest,
          disabledBackgroundColor: isDark
              ? const Color(0xFF4C5748)
              : const Color(0xFFD8E0D3),
          elevation: 0,
          minimumSize: const Size.fromHeight(50),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          minimumSize: const Size.fromHeight(50),
          side: BorderSide(color: outline, width: 1.5),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
