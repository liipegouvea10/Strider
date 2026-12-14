import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'strider_ui.dart';

class AcaoVisualPerfil extends StatelessWidget {
  const AcaoVisualPerfil({
    super.key,
    required this.icone,
    required this.titulo,
  });

  final IconData icone;
  final String titulo;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [StriderUI.surfaceRaised, StriderUI.surface],
          ),
          border: Border.all(color: StriderUI.divider),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              offset: Offset(0, 2),
              blurRadius: 3,
            ),
          ],
        ),
        child: Icon(icone, size: 18, color: Colors.white),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: TextoStrider(
          titulo,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}

class IconePerfil3D extends StatelessWidget {
  const IconePerfil3D(this.icone, {super.key, this.ativo = false});

  final IconData icone;
  final bool ativo;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(30),
    painter: _RelevoPerfil(icone, ativo),
  );
}

class _RelevoPerfil extends CustomPainter {
  const _RelevoPerfil(this.icone, this.ativo);

  final IconData icone;
  final bool ativo;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 32, size.height / 32);
    final cores = ativo
        ? const [Color(0xFF94F7C0), StriderUI.activeText, Color(0xFF11AF60)]
        : const [Colors.white, Color(0xFFC7C7C7), Color(0xFF838383)];
    final shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: cores,
    ).createShader(const Rect.fromLTWH(3, 3, 25, 27));

    void desenhar(Path path, {double? largura}) {
      final pincel = Paint()
        ..style = largura == null ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = largura ?? 1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(
        path.shift(const Offset(0, 2)),
        pincel..color = Colors.black,
      );
      canvas.drawPath(path, pincel..shader = shader);
    }

    switch (icone) {
      case Icons.shield_outlined:
        final escudo = Path()
          ..moveTo(16, 2)
          ..quadraticBezierTo(22, 5, 28, 6)
          ..lineTo(27, 16)
          ..quadraticBezierTo(26, 23, 16, 29)
          ..quadraticBezierTo(6, 23, 5, 16)
          ..lineTo(4, 6)
          ..quadraticBezierTo(10, 5, 16, 2)
          ..close();
        desenhar(escudo);
        final face = Path()
          ..moveTo(16, 6)
          ..lineTo(24, 9)
          ..lineTo(23, 17)
          ..quadraticBezierTo(22, 21, 16, 25)
          ..quadraticBezierTo(10, 21, 9, 17)
          ..lineTo(8, 9)
          ..close();
        canvas.drawPath(
          face,
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFF555555), StriderUI.surface],
            ).createShader(const Rect.fromLTWH(8, 6, 16, 19)),
        );
      case Icons.bolt_outlined:
        final raio = Path()
          ..moveTo(20, 2)
          ..lineTo(7, 18)
          ..lineTo(15, 18)
          ..lineTo(12, 30)
          ..lineTo(26, 13)
          ..lineTo(18, 13)
          ..close();
        desenhar(raio);
        canvas.drawPath(
          Path()
            ..moveTo(20, 2)
            ..lineTo(7, 18)
            ..lineTo(11, 16)
            ..close(),
          Paint()..color = const Color(0x88FFFFFF),
        );
      case Icons.assignment_outlined:
        desenhar(
          Path()
            ..addRRect(RRect.fromLTRBR(6, 7, 26, 27, const Radius.circular(3))),
          largura: 3,
        );
        desenhar(
          Path()
            ..moveTo(11, 8)
            ..lineTo(12, 5)
            ..quadraticBezierTo(16, 0, 20, 5)
            ..lineTo(21, 8)
            ..close(),
        );
        desenhar(
          Path()
            ..moveTo(11, 13)
            ..lineTo(21, 13)
            ..moveTo(11, 17)
            ..lineTo(21, 17)
            ..moveTo(11, 21)
            ..lineTo(18, 21),
          largura: 2,
        );
      case Icons.show_chart:
        desenhar(
          Path()
            ..moveTo(4, 23)
            ..lineTo(12, 15)
            ..lineTo(17, 20)
            ..lineTo(28, 8),
          largura: 3.8,
        );
      case Icons.emoji_events_outlined:
        desenhar(
          Path()
            ..moveTo(9, 8)
            ..lineTo(4, 8)
            ..quadraticBezierTo(3, 15, 11, 17)
            ..moveTo(23, 8)
            ..lineTo(28, 8)
            ..quadraticBezierTo(29, 15, 21, 17),
          largura: 2.5,
        );
        desenhar(
          Path()
            ..moveTo(8, 5)
            ..lineTo(24, 5)
            ..quadraticBezierTo(24, 18, 18, 20)
            ..lineTo(18, 24)
            ..lineTo(22, 25)
            ..lineTo(22, 28)
            ..lineTo(10, 28)
            ..lineTo(10, 25)
            ..lineTo(14, 24)
            ..lineTo(14, 20)
            ..quadraticBezierTo(8, 18, 8, 5)
            ..close(),
        );
        canvas.drawPath(
          Path()
            ..moveTo(10, 6)
            ..lineTo(14, 6)
            ..quadraticBezierTo(13, 13, 14, 17)
            ..quadraticBezierTo(11, 14, 10, 6),
          Paint()..color = const Color(0x66FFFFFF),
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RelevoPerfil oldDelegate) =>
      oldDelegate.icone != icone || oldDelegate.ativo != ativo;
}
