import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppPalette {
  const AppPalette.light()
    : primaryColor = const Color(0xFF195846),
      onPrimary = Colors.white,
      bgColor = const Color(0xFFF7F8F4),
      bgSecondary = const Color(0xFFEBF1EA),
      bgCard = Colors.white,
      textPrimary = const Color(0xFF182923),
      textSecondary = const Color(0xFF52635B),
      errorColor = const Color(0xFF9B3529),
      warningColor = const Color(0xFF80510C),
      infoColor = const Color(0xFF295E74),
      borderColor = const Color(0xFFD5DDD5),
      controlBorder = const Color(0xFF748978);

  const AppPalette.dark()
    : primaryColor = const Color(0xFFA0D5B9),
      onPrimary = const Color(0xFF122A20),
      bgColor = const Color(0xFF121E1A),
      bgSecondary = const Color(0xFF22362C),
      bgCard = const Color(0xFF1A2923),
      textPrimary = const Color(0xFFEFF5EF),
      textSecondary = const Color(0xFFB2C3B8),
      errorColor = const Color(0xFFFFB6A8),
      warningColor = const Color(0xFFF6D39D),
      infoColor = const Color(0xFFABD8EB),
      borderColor = const Color(0xFF374A40),
      controlBorder = const Color(0xFF778F81);

  final Color primaryColor;
  final Color onPrimary;
  final Color bgColor;
  final Color bgSecondary;
  final Color bgCard;
  final Color textPrimary;
  final Color textSecondary;
  final Color errorColor;
  final Color warningColor;
  final Color infoColor;
  final Color borderColor;
  final Color controlBorder;

  Color get successColor => primaryColor;

  BoxDecoration panel({Color? color}) => BoxDecoration(
    color: color ?? bgCard,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: borderColor),
  );
}

class AppTheme {
  static const lightPalette = AppPalette.light();
  static const darkPalette = AppPalette.dark();
  static const contentWidth = 760.0;

  static AppPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkPalette
      : lightPalette;

  static TextStyle display(BuildContext context, {double size = 34}) =>
      TextStyle(
        fontFamily: 'Newsreader',
        fontSize: size,
        fontWeight: FontWeight.w500,
        height: 1.04,
        letterSpacing: -0.8,
        color: of(context).textPrimary,
      );

  static ThemeData get lightTheme => _build(lightPalette, Brightness.light);

  static ThemeData get darkTheme => _build(darkPalette, Brightness.dark);

  static ThemeData _build(AppPalette palette, Brightness brightness) {
    OutlineInputBorder inputBorder(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: color, width: width),
        );

    final actionStyle = FilledButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    );
    final scheme =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF195846),
          brightness: brightness,
        ).copyWith(
          primary: palette.primaryColor,
          onPrimary: palette.onPrimary,
          surface: palette.bgCard,
          onSurface: palette.textPrimary,
          onSurfaceVariant: palette.textSecondary,
          secondaryContainer: palette.bgSecondary,
          onSecondaryContainer: palette.primaryColor,
          error: palette.errorColor,
          outline: palette.controlBorder,
          outlineVariant: palette.borderColor,
        );

    return ThemeData(
      fontFamily: 'Inter',
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.bgColor,
      appBarTheme: AppBarTheme(
        backgroundColor: palette.bgColor,
        foregroundColor: palette.textPrimary,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerColor: palette.borderColor,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.bgCard,
        border: inputBorder(palette.controlBorder),
        enabledBorder: inputBorder(palette.controlBorder),
        focusedBorder: inputBorder(palette.primaryColor, width: 2),
        errorBorder: inputBorder(palette.errorColor),
        focusedErrorBorder: inputBorder(palette.errorColor, width: 2),
        labelStyle: TextStyle(color: palette.textSecondary),
        hintStyle: TextStyle(color: palette.textSecondary),
        prefixIconColor: palette.textSecondary,
        suffixIconColor: palette.textSecondary,
        contentPadding: const EdgeInsets.all(16),
      ),
      filledButtonTheme: FilledButtonThemeData(style: actionStyle),
      elevatedButtonTheme: ElevatedButtonThemeData(style: actionStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: BorderSide(color: palette.controlBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.bgCard,
        indicatorColor: palette.bgSecondary,
        elevation: 0,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            color: palette.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        contentTextStyle: TextStyle(color: palette.onPrimary),
        backgroundColor: palette.primaryColor,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
