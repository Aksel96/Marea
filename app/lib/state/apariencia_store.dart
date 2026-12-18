import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../paletas.dart';
import '../theme.dart';

enum ModoTema { sistema, claro, oscuro }

/// Paleta de colores y tema claro u oscuro que eligió la persona.
class AparienciaStore extends ChangeNotifier with WidgetsBindingObserver {
  AparienciaStore() {
    WidgetsBinding.instance.addObserver(this);
  }

  PaletaMarea paleta = paletas.first;
  ModoTema modo = ModoTema.sistema;
  SharedPreferences? _p;

  bool get oscuro => switch (modo) {
    ModoTema.oscuro => true,
    ModoTema.claro => false,
    ModoTema.sistema =>
      PlatformDispatcher.instance.platformBrightness == Brightness.dark,
  };

  Future<void> cargar() async {
    _p = await SharedPreferences.getInstance();
    paleta = paletaPorId(_p!.getString('paleta'));
    modo = ModoTema.values.byName(_p!.getString('modoTema') ?? 'sistema');
    Marea.aplicar(paleta, oscuro: oscuro);
  }

  Future<void> elegirPaleta(PaletaMarea p) async {
    paleta = p;
    _aplicar();
    await _p?.setString('paleta', p.id);
  }

  Future<void> elegirModo(ModoTema m) async {
    modo = m;
    _aplicar();
    await _p?.setString('modoTema', m.name);
  }

  @override
  void didChangePlatformBrightness() {
    if (modo == ModoTema.sistema) _aplicar();
  }

  void _aplicar() {
    Marea.aplicar(paleta, oscuro: oscuro);
    notifyListeners();
    _reconstruirTodo();
  }

  /// Los colores de [Marea] se leen al construir cada pantalla, así que al cambiar
  /// de paleta se vuelve a construir todo el árbol conservando su estado.
  void _reconstruirTodo() {
    void marcar(Element e) {
      e.markNeedsBuild();
      e.visitChildren(marcar);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(marcar);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
