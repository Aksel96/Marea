import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'paletas.dart';

/// Colores de MARÉA. Se leen de la paleta y el tema (claro u oscuro) elegidos:
/// cambiarlos con [Marea.aplicar] y reconstruir la app los actualiza en todas las pantallas.
class Marea {
  static PaletaMarea _paleta = paletas.first;
  static bool _oscuro = false;

  static PaletaMarea get paleta => _paleta;
  static bool get oscuro => _oscuro;
  static Tonos get _t => _oscuro ? _paleta.oscuro : _paleta.claro;

  static void aplicar(PaletaMarea paleta, {required bool oscuro}) {
    _paleta = paleta;
    _oscuro = oscuro;
  }

  /// Texto, iconos y bordes de la marca sobre las superficies.
  static Color get marca => _t.marca;

  /// Fondo oscuro de la marca; el texto que va encima es blanco o [claro].
  static Color get profundo => _t.profundo;
  static Color get profundo2 => _t.profundo2;
  static Color get turquesa => _t.turquesa;
  static Color get agua => _t.agua;
  static Color get bruma => _t.bruma;

  /// Fondo de las pantallas.
  static Color get espuma => _t.espuma;

  /// Fondo de tarjetas, campos y menús.
  static Color get superficie => _t.superficie;

  /// Texto claro para ponerlo sobre [profundo].
  static Color get claro => _t.claro;
  static Color get tinta => _t.tinta;
  static Color get gris => _t.gris;
  static Color get linea => _t.linea;

  /// Botón destacado (Registrar) y su texto.
  static Color get acento => _t.acento;
  static Color get enAcento => _t.enAcento;
  static Color get laguna => _t.laguna;

  static Color get ingreso => _t.ingreso;
  static Color get ingresoSuave => _t.ingresoSuave;
  static Color get gasto => _t.gasto;
  static Color get gastoSuave => _t.gastoSuave;
  static Color get pendiente => _t.pendiente;
  static Color get pendienteSuave => _t.pendienteSuave;

  /// Blanco o casi negro, el que se lea mejor sobre [fondo].
  static Color sobre(Color fondo) =>
      fondo.computeLuminance() > .45 ? const Color(0xFF111111) : Colors.white;

  /// Colores para las categorías en las gráficas.
  static List<Color> get categorias => _t.categorias;

  static ThemeData tema() {
    final t = _t;
    final r = _paleta.redondez;
    final brillo = _oscuro ? Brightness.dark : Brightness.light;
    final esquema =
        ColorScheme.fromSeed(
          seedColor: t.profundo,
          brightness: brillo,
        ).copyWith(
          primary: t.marca,
          onPrimary: t.espuma,
          secondary: t.turquesa,
          secondaryContainer: t.agua,
          onSecondaryContainer: t.marca,
          surface: t.espuma,
          onSurface: t.tinta,
          onSurfaceVariant: t.gris,
          surfaceContainerLowest: t.superficie,
          surfaceContainerLow: t.espuma,
          surfaceContainer: t.superficie,
          surfaceContainerHigh: t.superficie,
          surfaceContainerHighest: t.bruma,
          outline: t.gris,
          outlineVariant: t.linea,
          error: t.gasto,
        );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: esquema,
      scaffoldBackgroundColor: t.espuma,
    );
    final text = GoogleFonts.montserratTextTheme(base.textTheme)
        .apply(bodyColor: t.tinta, displayColor: t.tinta);
    final botonFondo = t.profundo;
    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: t.espuma,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: t.tinta,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      cardTheme: CardThemeData(
        color: t.superficie,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20 * r),
          side: BorderSide(color: t.linea),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: botonFondo,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16 * r),
          ),
          textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.marca,
          minimumSize: const Size(48, 52),
          side: BorderSide(color: t.linea, width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16 * r),
          ),
          textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: t.marca),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: t.acento,
        foregroundColor: t.enAcento,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.superficie,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14 * r),
          borderSide: BorderSide(color: t.linea),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14 * r),
          borderSide: BorderSide(color: t.linea),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14 * r),
          borderSide: BorderSide(color: t.marca, width: 1.6),
        ),
        labelStyle: TextStyle(color: t.gris),
        hintStyle: TextStyle(color: t.gris),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: t.superficie,
        selectedColor: t.profundo,
        side: BorderSide(color: t.linea),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12 * r),
        ),
        labelStyle: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        secondaryLabelStyle: text.bodyMedium?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
        checkmarkColor: Colors.white,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.superficie,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24 * r),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.espuma,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: t.espuma,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: t.superficie,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: t.superficie,
        indicatorColor: t.agua,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStatePropertyAll(
          text.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            letterSpacing: 0,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: t.bruma,
        indicatorColor: t.agua,
      ),
      dividerTheme: DividerThemeData(color: t.linea, space: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: t.profundo,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14 * r),
        ),
      ),
    );
  }
}
