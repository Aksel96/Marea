import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class Marea {
  // Paleta "Marea", la misma de web_negocio/css/estilos.css.
  static const profundo = Color(0xFF0E3A4A); // azul petróleo · confianza
  static const profundo2 = Color(0xFF175365);
  static const turquesa = Color(0xFF63BDB4);
  static const agua = Color(0xFFD7EDEA);
  static const bruma = Color(0xFFE8F1F0);
  static const espuma = Color(0xFFF5F9F8); // fondo
  static const tinta = Color(0xFF0B2029);
  static const gris = Color(0xFF546B74);
  static const linea = Color(0xFFD3E2E0);
  static const mango = Color(0xFFF6B13D); // acción principal
  static const laguna = Color(0xFF0B6B6A);

  static const ingreso = Color(0xFF1C7A52);
  static const ingresoSuave = Color(0xFFDFF1E7);
  static const gasto = Color(0xFFB5473C); // coral
  static const gastoSuave = Color(0xFFF9E4E1);
  static const pendiente = Color(0xFF9A6A0C);
  static const pendienteSuave = Color(0xFFFDF0D3);

  /// Paleta para categorías en gráficas (validada sobre fondo claro).
  static const categorias = [
    Color(0xFF0E3A4A),
    Color(0xFFC4553F),
    Color(0xFF2F9E93),
    Color(0xFFC98A14),
    Color(0xFF4F7EA8),
    Color(0xFF8F5E8C),
    Color(0xFF9FB0B4),
  ];

  static ThemeData theme() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: profundo,
        primary: profundo,
        secondary: turquesa,
        surface: espuma,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: espuma,
    );
    final text = GoogleFonts.montserratTextTheme(base.textTheme).apply(
      bodyColor: tinta,
      displayColor: tinta,
    );
    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: espuma,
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
          backgroundColor: profundo,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: profundo,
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
          borderSide: const BorderSide(color: profundo, width: 1.6),
        ),
        labelStyle: const TextStyle(color: gris),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: Colors.white,
        selectedColor: profundo,
        side: const BorderSide(color: linea),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        secondaryLabelStyle:
            text.bodyMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
        checkmarkColor: Colors.white,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: mango,
        foregroundColor: tinta,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: agua,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStatePropertyAll(
          text.labelMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 10.5, letterSpacing: 0),
        ),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: bruma,
        indicatorColor: agua,
      ),
      dividerTheme: const DividerThemeData(color: linea, space: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: profundo,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
