import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class Marea {
  static const verde = Color(0xFF173B38); // verde profundo · confianza
  static const verde2 = Color(0xFF24524D);
  static const salvia = Color(0xFF9BAF9C); // equilibrio y crecimiento
  static const salviaClaro = Color(0xFFDDE6DD);
  static const beige = Color(0xFFEDE7DC); // calidez
  static const blanco = Color(0xFFFAF9F6); // blanco cálido
  static const tinta = Color(0xFF1E2423);
  static const gris = Color(0xFF6B7471);
  static const linea = Color(0xFFE4DED2);

  static const ingreso = Color(0xFF2F7A5B);
  static const ingresoSuave = Color(0xFFE1EFE7);
  static const gasto = Color(0xFFB4593F); // terracota
  static const gastoSuave = Color(0xFFF6E4DD);
  static const pendiente = Color(0xFFB88A2E);
  static const pendienteSuave = Color(0xFFF5ECD6);

  /// Paleta para categorías en gráficas (validada sobre fondo claro).
  static const categorias = [
    Color(0xFF173B38),
    Color(0xFFB4593F),
    Color(0xFF6F9A84),
    Color(0xFFC9A15A),
    Color(0xFF52707E),
    Color(0xFF9A6B8B),
    Color(0xFFB8B0A1),
  ];

  static ThemeData theme() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: verde,
        primary: verde,
        secondary: salvia,
        surface: blanco,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: blanco,
    );
    final text = GoogleFonts.montserratTextTheme(base.textTheme).apply(
      bodyColor: tinta,
      displayColor: tinta,
    );
    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: blanco,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: tinta,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: linea),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: verde,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: verde,
          minimumSize: const Size(48, 52),
          side: const BorderSide(color: linea, width: 1.4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: linea),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: linea),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: verde, width: 1.6),
        ),
        labelStyle: const TextStyle(color: gris),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: Colors.white,
        selectedColor: verde,
        side: const BorderSide(color: linea),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        secondaryLabelStyle:
            text.bodyMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
        checkmarkColor: Colors.white,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: salviaClaro,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStatePropertyAll(
          text.labelMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 10.5, letterSpacing: 0),
        ),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: beige,
        indicatorColor: salviaClaro,
      ),
      dividerTheme: const DividerThemeData(color: linea, space: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: verde,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
