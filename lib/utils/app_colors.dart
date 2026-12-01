import 'package:flutter/material.dart';

/// Theme-dependent colors. Registered as a [ThemeExtension] so they lerp
/// smoothly when the user switches between light and dark themes.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.cardBackground,
    required this.cardBorder,
    required this.inputBackground,
    required this.primaryText,
    required this.secondaryText,
    required this.tertiaryText,
  });

  static const dark = AppPalette(
    background: Colors.black,
    cardBackground: Color(0xFF1A1A1A),
    cardBorder: Color(0xFF2A2A2A),
    inputBackground: Color(0xFF262626),
    primaryText: Colors.white,
    secondaryText: Color(0xFF9E9E9E),
    tertiaryText: Color(0xFF616161),
  );

  static const light = AppPalette(
    background: Color(0xFFF5F5F5),
    cardBackground: Colors.white,
    cardBorder: Color(0xFFE0E0E0),
    inputBackground: Color(0xFFF0F0F0),
    primaryText: Colors.black,
    secondaryText: Color(0xFF616161),
    tertiaryText: Color(0xFF9E9E9E),
  );

  final Color background;
  final Color cardBackground;
  final Color cardBorder;
  final Color inputBackground;
  final Color primaryText;
  final Color secondaryText;
  final Color tertiaryText;

  @override
  AppPalette copyWith({
    Color? background,
    Color? cardBackground,
    Color? cardBorder,
    Color? inputBackground,
    Color? primaryText,
    Color? secondaryText,
    Color? tertiaryText,
  }) {
    return AppPalette(
      background: background ?? this.background,
      cardBackground: cardBackground ?? this.cardBackground,
      cardBorder: cardBorder ?? this.cardBorder,
      inputBackground: inputBackground ?? this.inputBackground,
      primaryText: primaryText ?? this.primaryText,
      secondaryText: secondaryText ?? this.secondaryText,
      tertiaryText: tertiaryText ?? this.tertiaryText,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      inputBackground: Color.lerp(inputBackground, other.inputBackground, t)!,
      primaryText: Color.lerp(primaryText, other.primaryText, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
      tertiaryText: Color.lerp(tertiaryText, other.tertiaryText, t)!,
    );
  }
}

class AppColors {
  static bool isDark(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  static AppPalette _palette(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppPalette>() ??
        (theme.brightness == Brightness.dark
            ? AppPalette.dark
            : AppPalette.light);
  }

  // Background Colors
  static Color background(BuildContext context) => _palette(context).background;

  static Color cardBackground(BuildContext context) =>
      _palette(context).cardBackground;

  static Color cardBorder(BuildContext context) => _palette(context).cardBorder;

  static Color inputBackground(BuildContext context) =>
      _palette(context).inputBackground;

  // Text Colors
  static Color primaryText(BuildContext context) =>
      _palette(context).primaryText;

  static Color secondaryText(BuildContext context) =>
      _palette(context).secondaryText;

  static Color tertiaryText(BuildContext context) =>
      _palette(context).tertiaryText;

  // Accent Colors (tetap sama di dark/light)
  static const Color green = Color(0xFF8BC34A);
  static const Color lightGreen = Color(0xFFCDDC39);
  static const Color blue = Color(0xFF03A9F4);
  static const Color red = Color(0xFFFF6B6B);
  static const Color orange = Color(0xFFFF9800);
  static const Color purple = Color(0xFFAA96DA);

  // Icon Colors
  static Color iconColor(BuildContext context) => primaryText(context);

  static Color iconColorSecondary(BuildContext context) =>
      secondaryText(context);
}
