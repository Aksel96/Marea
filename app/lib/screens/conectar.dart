import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/google_auth.dart';
import '../state/finanzas_store.dart';
import '../theme.dart';

/// Hoja inferior para conectar Google Sheets (nueva o existente).
Future<bool?> mostrarConectar(BuildContext context, {String? nombre}) =>
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Marea.espuma,
      constraints: const BoxConstraints(maxWidth: 560),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _Conectar(nombre: nombre),
    );

class _Conectar extends StatefulWidget {
  const _Conectar({this.nombre});
  final String? nombre;
  @override
  State<_Conectar> createState() => _ConectarState();
}

class _ConectarState extends State<_Conectar> {
  bool _existente = false;
  bool _trabajando = false;
  String? _error;

  Future<void> _conectar() async {
    final s = context.read<FinanzasStore>();
    setState(() {
      _trabajando = true;
      _error = null;
    });
    try {
      await s.conectarGoogle(recuperar: _existente, nombre: widget.nombre);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _trabajando = false;
        _error =
            s.error ??
            'No se completó la conexión con Google. Inténtalo de nuevo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final configurado = GoogleAuth().configurado;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        18,
        22,
        22 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Marea.linea,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Marea.ingresoSuave,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.table_chart_rounded, color: Marea.ingreso),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Conectar con Google Sheets',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Todo lo que registres aparecerá en tu hoja de Google en segundos, y lo que cambies en la hoja '
            'aparecerá en la app. Tu hoja es tuya: vive en tu Google Drive.',
            style: TextStyle(color: Marea.gris, height: 1.45),
          ),
          const SizedBox(height: 18),
          _Opcion(
            titulo: 'Crear una hoja nueva',
            texto: 'Recomendado. La preparamos con pestañas de Movimientos, Resumen y Catálogos.',
            icono: Icons.auto_awesome_rounded,
            activo: !_existente,
            onTap: () => setState(() => _existente = false),
          ),
          const SizedBox(height: 10),
          _Opcion(
            titulo: 'Recuperar mi negocio',
            texto: 'Ya usaste MARÉA en otro teléfono o navegador: buscamos tu hoja en tu cuenta de Google.',
            icono: Icons.restore_rounded,
            activo: _existente,
            onTap: () => setState(() => _existente = true),
          ),
          if (!configurado) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Marea.pendienteSuave,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Configuración pendiente: esta versión aún no tiene un ID de cliente de Google '
                '(GOOGLE_CLIENT_ID). Consulta el README para activarlo.',
                style: TextStyle(fontSize: 12.5, height: 1.4),
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Marea.gasto, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _trabajando ? null : _conectar,
              icon: _trabajando
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.login_rounded),
              label: Text(_trabajando ? 'Conectando…' : 'Continuar con Google'),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'MARÉA sólo puede ver y editar las hojas que ella misma crea, no el resto de tu Drive. '
            'Nunca te pediremos contraseñas bancarias.',
            style: TextStyle(color: Marea.gris, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.titulo,
    required this.texto,
    required this.icono,
    required this.activo,
    required this.onTap,
  });
  final String titulo, texto;
  final IconData icono;
  final bool activo;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: activo ? Marea.agua.withValues(alpha: .5) : Marea.superficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: activo ? Marea.marca : Marea.linea,
          width: activo ? 1.6 : 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icono, color: Marea.marca),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  texto,
                  style: TextStyle(
                    color: Marea.gris,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            activo
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            color: activo ? Marea.marca : Marea.linea,
          ),
        ],
      ),
    ),
  );
}
