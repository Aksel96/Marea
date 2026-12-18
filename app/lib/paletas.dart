import 'package:material_ui/material_ui.dart';

/// Todos los colores que usa la app, con un nombre por su función.
/// Cada paleta define un juego para el tema claro y otro para el oscuro.
class Tonos {
  const Tonos({
    required this.marca,
    required this.profundo,
    required this.profundo2,
    required this.turquesa,
    required this.agua,
    required this.bruma,
    required this.espuma,
    required this.superficie,
    required this.claro,
    required this.tinta,
    required this.gris,
    required this.linea,
    required this.acento,
    required this.enAcento,
    required this.laguna,
    required this.ingreso,
    required this.ingresoSuave,
    required this.gasto,
    required this.gastoSuave,
    required this.pendiente,
    required this.pendienteSuave,
    required this.categorias,
  });

  /// Color de la marca para texto, iconos y bordes sobre las superficies.
  final Color marca;

  /// Fondo oscuro de la marca (tarjetas principales y botones); lleva texto blanco encima.
  final Color profundo, profundo2;
  final Color turquesa;

  /// Fondos suaves: selección y relleno.
  final Color agua, bruma;

  /// Fondo de las pantallas y de las tarjetas.
  final Color espuma, superficie;

  /// Texto claro que va sobre `profundo`.
  final Color claro;
  final Color tinta, gris, linea;

  /// Botón destacado (Registrar) y el color de su texto.
  final Color acento, enAcento;
  final Color laguna;
  final Color ingreso,
      ingresoSuave,
      gasto,
      gastoSuave,
      pendiente,
      pendienteSuave;
  final List<Color> categorias;
}

class PaletaMarea {
  const PaletaMarea({
    required this.id,
    required this.nombre,
    required this.descripcion,
    required this.claro,
    required this.oscuro,
    this.redondez = 1,
  });
  final String id, nombre, descripcion;
  final Tonos claro, oscuro;

  /// Multiplica el radio de las esquinas: más alto se ve más tierno.
  final double redondez;
}

const _marea = PaletaMarea(
  id: 'marea',
  nombre: 'Marea',
  descripcion: 'Azul petróleo y mango. Serio y de confianza.',
  claro: Tonos(
    marca: Color(0xFF0E3A4A),
    profundo: Color(0xFF0E3A4A),
    profundo2: Color(0xFF175365),
    turquesa: Color(0xFF63BDB4),
    agua: Color(0xFFD7EDEA),
    bruma: Color(0xFFE8F1F0),
    espuma: Color(0xFFF5F9F8),
    superficie: Color(0xFFFFFFFF),
    claro: Color(0xFFF5F9F8),
    tinta: Color(0xFF0B2029),
    gris: Color(0xFF546B74),
    linea: Color(0xFFD3E2E0),
    acento: Color(0xFFF6B13D),
    enAcento: Color(0xFF0B2029),
    laguna: Color(0xFF0B6B6A),
    ingreso: Color(0xFF1C7A52),
    ingresoSuave: Color(0xFFDFF1E7),
    gasto: Color(0xFFB5473C),
    gastoSuave: Color(0xFFF9E4E1),
    pendiente: Color(0xFF9A6A0C),
    pendienteSuave: Color(0xFFFDF0D3),
    categorias: [
      Color(0xFF0E3A4A),
      Color(0xFFC4553F),
      Color(0xFF2F9E93),
      Color(0xFFC98A14),
      Color(0xFF4F7EA8),
      Color(0xFF8F5E8C),
      Color(0xFF9FB0B4),
    ],
  ),
  oscuro: Tonos(
    marca: Color(0xFF7FD3CB),
    profundo: Color(0xFF12495B),
    profundo2: Color(0xFF1B5F75),
    turquesa: Color(0xFF63BDB4),
    agua: Color(0xFF1B3A44),
    bruma: Color(0xFF16303A),
    espuma: Color(0xFF0A1A21),
    superficie: Color(0xFF12272F),
    claro: Color(0xFFE8F4F2),
    tinta: Color(0xFFE6F1F0),
    gris: Color(0xFF9DB4BA),
    linea: Color(0xFF25414B),
    acento: Color(0xFFF6B13D),
    enAcento: Color(0xFF0B2029),
    laguna: Color(0xFF63BDB4),
    ingreso: Color(0xFF4CC38A),
    ingresoSuave: Color(0xFF153A2C),
    gasto: Color(0xFFF08A7E),
    gastoSuave: Color(0xFF3D1E1D),
    pendiente: Color(0xFFE8B04A),
    pendienteSuave: Color(0xFF3A2D10),
    categorias: [
      Color(0xFF7FD3CB),
      Color(0xFFF08A7E),
      Color(0xFF63BDB4),
      Color(0xFFE8B04A),
      Color(0xFF7FA9D4),
      Color(0xFFC08BBB),
      Color(0xFF8FA3A8),
    ],
  ),
);

const _minimal = PaletaMarea(
  id: 'minimal',
  nombre: 'Minimalista',
  descripcion: 'Blanco, negro y grises. Sin distracciones.',
  claro: Tonos(
    marca: Color(0xFF111111),
    profundo: Color(0xFF111111),
    profundo2: Color(0xFF2B2B2B),
    turquesa: Color(0xFF9A9A9A),
    agua: Color(0xFFECECEC),
    bruma: Color(0xFFF2F2F2),
    espuma: Color(0xFFFAFAFA),
    superficie: Color(0xFFFFFFFF),
    claro: Color(0xFFFAFAFA),
    tinta: Color(0xFF111111),
    gris: Color(0xFF666666),
    linea: Color(0xFFE4E4E4),
    acento: Color(0xFF111111),
    enAcento: Color(0xFFFFFFFF),
    laguna: Color(0xFF333333),
    ingreso: Color(0xFF1E7B4F),
    ingresoSuave: Color(0xFFE4F2EA),
    gasto: Color(0xFFB3382C),
    gastoSuave: Color(0xFFF7E5E3),
    pendiente: Color(0xFF8A6100),
    pendienteSuave: Color(0xFFF7EDD2),
    categorias: [
      Color(0xFF111111),
      Color(0xFFB3382C),
      Color(0xFF6B8F7B),
      Color(0xFFB8903A),
      Color(0xFF5C7080),
      Color(0xFF8E6F86),
      Color(0xFFB5B5B5),
    ],
  ),
  oscuro: Tonos(
    marca: Color(0xFFE9E5DD),
    profundo: Color(0xFF2E2C29),
    profundo2: Color(0xFF3B3935),
    turquesa: Color(0xFF8F8A80),
    agua: Color(0xFF2F2D2A),
    bruma: Color(0xFF262421),
    espuma: Color(0xFF171614),
    superficie: Color(0xFF201F1C),
    claro: Color(0xFFEFEBE4),
    tinta: Color(0xFFECE8E1),
    gris: Color(0xFFA6A196),
    linea: Color(0xFF353330),
    acento: Color(0xFFE9E5DD),
    enAcento: Color(0xFF1B1A18),
    laguna: Color(0xFFCFC9BE),
    ingreso: Color(0xFF7DBF9C),
    ingresoSuave: Color(0xFF1C2A23),
    gasto: Color(0xFFE59086),
    gastoSuave: Color(0xFF332120),
    pendiente: Color(0xFFD9B068),
    pendienteSuave: Color(0xFF30281A),
    categorias: [
      Color(0xFFE9E5DD),
      Color(0xFFE59086),
      Color(0xFF86B8A0),
      Color(0xFFD9B068),
      Color(0xFF8FA6B8),
      Color(0xFFB99BB0),
      Color(0xFF8F8A80),
    ],
  ),
);

const _rosa = PaletaMarea(
  id: 'rosa',
  nombre: 'Rosa empolvado',
  descripcion: 'Rosas apagados y cálidos, con esquinas suaves.',
  redondez: 1.2,
  claro: Tonos(
    marca: Color(0xFF9A4C62),
    profundo: Color(0xFF9A4C62),
    profundo2: Color(0xFFB0687B),
    turquesa: Color(0xFFD9A5B2),
    agua: Color(0xFFF1DEE0),
    bruma: Color(0xFFF6EAEA),
    espuma: Color(0xFFFAF5F3),
    superficie: Color(0xFFFFFDFC),
    claro: Color(0xFFFAF5F3),
    tinta: Color(0xFF3A2A2E),
    gris: Color(0xFF745E63),
    linea: Color(0xFFEAD9D9),
    acento: Color(0xFFE3B2BB),
    enAcento: Color(0xFF4A2230),
    laguna: Color(0xFF84405A),
    ingreso: Color(0xFF3F7D63),
    ingresoSuave: Color(0xFFE4EFE8),
    gasto: Color(0xFFB04A45),
    gastoSuave: Color(0xFFF6E1DE),
    pendiente: Color(0xFF8F6420),
    pendienteSuave: Color(0xFFF5EAD0),
    categorias: [
      Color(0xFF9A4C62),
      Color(0xFF7C6A9B),
      Color(0xFF5E8F7B),
      Color(0xFFC49A5A),
      Color(0xFF6F8DA8),
      Color(0xFFC98A96),
      Color(0xFFB9A9AC),
    ],
  ),
  oscuro: Tonos(
    marca: Color(0xFFE0A9B7),
    profundo: Color(0xFF8A4559),
    profundo2: Color(0xFF9C5569),
    turquesa: Color(0xFFD79DAC),
    agua: Color(0xFF3A2B31),
    bruma: Color(0xFF30252A),
    espuma: Color(0xFF1D1618),
    superficie: Color(0xFF281E21),
    claro: Color(0xFFF6E9EA),
    tinta: Color(0xFFF0E4E4),
    gris: Color(0xFFB3A0A4),
    linea: Color(0xFF43343A),
    acento: Color(0xFFE0A9B7),
    enAcento: Color(0xFF3A1822),
    laguna: Color(0xFFE0A9B7),
    ingreso: Color(0xFF7CC4A0),
    ingresoSuave: Color(0xFF1D3329),
    gasto: Color(0xFFEE948B),
    gastoSuave: Color(0xFF3C211F),
    pendiente: Color(0xFFDDB063),
    pendienteSuave: Color(0xFF38290F),
    categorias: [
      Color(0xFFE0A9B7),
      Color(0xFFB4A0D0),
      Color(0xFF86C2A5),
      Color(0xFFDDB063),
      Color(0xFF8FB0CC),
      Color(0xFFEE948B),
      Color(0xFFB3A0A4),
    ],
  ),
);

const paletas = [_marea, _minimal, _rosa];

PaletaMarea paletaPorId(String? id) =>
    paletas.firstWhere((p) => p.id == id, orElse: () => paletas.first);
