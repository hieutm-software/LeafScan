import 'package:material_ui/material_ui.dart';

class AppTheme {
  static const Color navy = Color(0xFF0B1F33);
  static const Color teal = Color(0xFF00C896);
  static const Color surfaceLight = Color(0xFFF5F7FA);
  static const Color darkSurface = Color(0xFF14181F);
  static const Color darkChipBg = Color(0xFF232A35);
  static const Color darkChipBorder = Color(0xFF3A4352);

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: teal,
      primary: navy,
      secondary: teal,
      surface: surfaceLight,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surfaceLight,
      appBarTheme: const AppBarTheme(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: teal,
        foregroundColor: navy,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: navy,
        disabledColor: Colors.grey.shade200,
        labelStyle: WidgetStateTextStyle.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            color: isSelected ? Colors.white : navy,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          );
        }),
        checkmarkColor: Colors.white,
        side: BorderSide(color: Colors.grey.shade300),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0.5,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
      ),
    );
  }

  static ThemeData darkScanner() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: teal,
      primary: teal,
      secondary: teal,
      surface: darkSurface,
      brightness: Brightness.dark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: Colors.black,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: darkChipBg,
        contentTextStyle: TextStyle(color: Colors.white),
      ),
    );
  }
}
