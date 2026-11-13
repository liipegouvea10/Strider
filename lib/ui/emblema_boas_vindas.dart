import 'package:flutter/material.dart';

/// Marca vetorial: mantém o recorte nítido em qualquer densidade de tela.
class EmblemaBoasVindas extends StatelessWidget {
  const EmblemaBoasVindas({super.key, this.size = 104});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Logotipo Strider',
    image: true,
    child: CustomPaint(
      size: Size.square(size),
      painter: const _EmblemaPainter(),
    ),
  );
}

class _EmblemaPainter extends CustomPainter {
  const _EmblemaPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final badge = Path()
      ..moveTo(44, 5)
      ..quadraticBezierTo(50, 1, 56, 5)
      ..lineTo(88, 23)
      ..quadraticBezierTo(94, 27, 94, 34)
      ..lineTo(94, 66)
      ..quadraticBezierTo(94, 73, 88, 77)
      ..lineTo(56, 95)
      ..quadraticBezierTo(50, 99, 44, 95)
      ..lineTo(12, 77)
      ..quadraticBezierTo(6, 73, 6, 66)
      ..lineTo(6, 34)
      ..quadraticBezierTo(6, 27, 12, 23)
      ..close();
    canvas.drawShadow(badge, const Color(0xAA19A94D), 14, true);
    canvas.drawShadow(badge, Colors.black, 7, true);
    canvas.drawPath(
      badge.shift(const Offset(0, 3)),
      Paint()..color = const Color(0xFF075527),
    );
    canvas.drawPath(
      badge,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8AFFB1), Color(0xFF38E875), Color(0xFF19A94D)],
        ).createShader(const Rect.fromLTWH(0, 0, 100, 100)),
    );
    canvas.drawPath(
      badge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..color = const Color(0x668AFFB1),
    );

    // As diagonais do S sugerem movimento sem depender de uma fonte itálica.
    canvas.translate(6, 3);
    canvas.scale(.9);
    final s = Path()
      ..moveTo(79, 24)
      ..lineTo(43, 24)
      ..cubicTo(28, 24, 24, 35, 22, 44)
      ..cubicTo(20, 53, 26, 58, 36, 61)
      ..lineTo(56, 67)
      ..cubicTo(59, 68, 58, 72, 53, 72)
      ..lineTo(23, 72)
      ..lineTo(19, 85)
      ..lineTo(54, 85)
      ..cubicTo(69, 85, 75, 77, 78, 66)
      ..cubicTo(80, 56, 76, 49, 65, 46)
      ..lineTo(44, 40)
      ..cubicTo(39, 39, 40, 36, 45, 36)
      ..lineTo(75, 36)
      ..close();
    canvas.drawPath(s, Paint()..color = const Color(0xFF06140B));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EmblemaPainter oldDelegate) => false;
}
