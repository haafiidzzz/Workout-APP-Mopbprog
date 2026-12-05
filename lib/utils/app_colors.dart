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
    background: Color(0xFF0E1410),
    cardBackground: Color(0xFF171F19),
    cardBorder: Color(0xFF2B382D),
    inputBackground: Color(0xFF202A22),
    primaryText: Color(0xFFF4F8F0),
    secondaryText: Color(0xFFA7B4A5),
    tertiaryText: Color(0xFF7D8B7C),
  );

  static const light = AppPalette(
    background: Color(0xFFF3F6EF),
    cardBackground: Colors.white,
    cardBorder: Color(0xFFDCE5D5),
    inputBackground: Color(0xFFEBF0E7),
    primaryText: Color(0xFF172018),
    secondaryText: Color(0xFF536252),
    tertiaryText: Color(0xFF819080),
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
  static const Color green = Color(0xFF9DCD47);
  static const Color lightGreen = Color(0xFFC5E96B);
  static const Color blue = Color(0xFF53BCEB);
  static const Color red = Color(0xFFFF7770);
  static const Color orange = Color(0xFFF3A447);
  static const Color purple = Color(0xFFAA96DA);

  // Icon Colors
  static Color iconColor(BuildContext context) => primaryText(context);

  static Color iconColorSecondary(BuildContext context) =>
      secondaryText(context);
}
