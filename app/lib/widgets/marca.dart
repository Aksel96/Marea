import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Símbolo de ola de MARÉA.
class OlaLogo extends StatelessWidget {
  const OlaLogo({super.key, this.size = 40, this.fondo, this.ola});
  final double size;
  final Color? fondo, ola;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _OlaPainter(fondo ?? Marea.profundo, ola ?? Marea.claro),
    ),
  );
}

class _OlaPainter extends CustomPainter {
  _OlaPainter(this.fondo, this.ola);
  final Color fondo, ola;

  @override
  void paint(Canvas c, Size s) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & s,
      Radius.circular(s.width * .3),
    );
    c.drawRRect(r, Paint()..color = fondo);
    final p = Paint()
      ..color = ola
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .085
      ..strokeCap = StrokeCap.round;
    for (var k = 0; k < 2; k++) {
      final y = s.height * (.44 + k * .2);
      final path = Path()..moveTo(s.width * .2, y);
      path.cubicTo(
        s.width * .35,
        y - s.height * .17,
        s.width * .45,
        y + s.height * .17,
        s.width * .6,
        y,
      );
      path.cubicTo(
        s.width * .68,
        y - s.height * .09,
        s.width * .74,
        y - s.height * .06,
        s.width * .8,
        y,
      );
      c.drawPath(path, p..color = k == 0 ? ola : ola.withValues(alpha: .55));
    }
  }

  @override
  bool shouldRepaint(_OlaPainter o) => o.fondo != fondo || o.ola != ola;
}

class Marca extends StatelessWidget {
  const Marca({super.key, this.claro = false, this.size = 34});
  final bool claro;
  final double size;
  @override
  Widget build(BuildContext context) {
    final color = claro ? Marea.espuma : Marea.marca;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OlaLogo(
          size: size,
          fondo: claro ? Marea.espuma : Marea.profundo,
          ola: claro ? Marea.profundo : Marea.espuma,
        ),
        const SizedBox(width: 10),
        Text(
          'MARÉA',
          style: TextStyle(
            fontSize: size * .58,
            fontWeight: FontWeight.w800,
            letterSpacing: 3,
            color: color,
          ),
        ),
      ],
    );
  }
}
