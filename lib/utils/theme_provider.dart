import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_colors.dart';
import 'motion.dart';

class ThemeProvider extends ChangeNotifier {
  bool _isDarkMode = true;

  bool get isDarkMode => _isDarkMode;

  ThemeProvider() {
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    _isDarkMode = prefs.getBool('isDarkMode') ?? true;
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _isDarkMode = !_isDarkMode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', _isDarkMode);
    notifyListeners();
  }

  TextTheme _textTheme(Brightness brightness) {
    final base = brightness == Brightness.dark
        ? Typography.material2021().white
        : Typography.material2021().black;
    final body = base.apply(fontFamily: 'PushXInter');
    TextStyle display(TextStyle? style) =>
        style?.copyWith(fontFamily: 'PushXBricolage') ?? const TextStyle();
    return body.copyWith(
      displayLarge: display(body.displayLarge),
      displayMedium: display(body.displayMedium),
      displaySmall: display(body.displaySmall),
      headlineLarge: display(body.headlineLarge),
      headlineMedium: display(body.headlineMedium),
      headlineSmall: display(body.headlineSmall),
      titleLarge: display(body.titleLarge),
    );
  }

  InputDecorationTheme _inputDecoration(AppPalette palette) =>
      InputDecorationTheme(
        filled: true,
        fillColor: palette.inputBackground,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        labelStyle: TextStyle(color: palette.secondaryText),
        hintStyle: TextStyle(color: palette.tertiaryText),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.green, width: 1.6),
        ),
      );

  ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'PushXInter',
      textTheme: _textTheme(Brightness.dark),
      scaffoldBackgroundColor: AppPalette.dark.background,
      primaryColor: AppColors.green,
      cardColor: AppPalette.dark.cardBackground,
      dividerColor: AppPalette.dark.cardBorder,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.green,
        onPrimary: Color(0xFF172012),
        secondary: AppColors.blue,
        surface: Color(0xFF171F19),
      ),
      inputDecorationTheme: _inputDecoration(AppPalette.dark),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.green,
          foregroundColor: const Color(0xFF172012),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppPalette.dark.cardBackground,
        contentTextStyle: const TextStyle(color: Color(0xFFF4F8F0)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      pageTransitionsTheme: AppMotion.pageTransitionsTheme,
      extensions: const [AppPalette.dark],
    );
  }

  ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: 'PushXInter',
      textTheme: _textTheme(Brightness.light),
      scaffoldBackgroundColor: AppPalette.light.background,
      primaryColor: const Color(0xFF557E24),
      cardColor: Colors.white,
      dividerColor: AppPalette.light.cardBorder,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF557E24),
        onPrimary: Colors.white,
        secondary: Color(0xFF287A9F),
        surface: Colors.white,
      ),
      inputDecorationTheme: _inputDecoration(AppPalette.light),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF557E24),
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF172018),
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      pageTransitionsTheme: AppMotion.pageTransitionsTheme,
      extensions: const [AppPalette.light],
    );
  }
}
