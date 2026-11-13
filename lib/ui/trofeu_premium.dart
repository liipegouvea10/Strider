import 'package:flutter/material.dart';

class TrofeuPremium extends StatelessWidget {
  const TrofeuPremium({
    super.key,
    required this.unlocked,
    this.color = const Color(0xFFFFC86B),
    this.size = 88,
  });
  final bool unlocked;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
    label: unlocked ? 'Troféu desbloqueado' : 'Troféu bloqueado',
    image: true,
    child: SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (unlocked)
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [color.withValues(alpha: .24), Colors.transparent],
                ),
              ),
            ),
          Opacity(
            opacity: unlocked ? 1 : .28,
            child: CustomPaint(
              painter: _PintorTrofeu(
                unlocked ? color : const Color(0xFF69707C),
              ),
            ),
          ),
          if (!unlocked)
            const Align(
              alignment: Alignment.bottomRight,
              child: Icon(Icons.lock_rounded, size: 22, color: Colors.white38),
            ),
        ],
      ),
    ),
  );
}

class _PintorTrofeu extends CustomPainter {
  const _PintorTrofeu(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final handle = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = color.withValues(alpha: .65);
    canvas.drawArc(const Rect.fromLTWH(12, 24, 24, 30), 1.4, 4, false, handle);
    canvas.drawArc(const Rect.fromLTWH(64, 24, 24, 30), -2.3, 4, false, handle);
    final cup = Path()
      ..moveTo(26, 20)
      ..lineTo(74, 20)
      ..lineTo(70, 45)
      ..quadraticBezierTo(68, 60, 54, 64)
      ..lineTo(54, 76)
      ..lineTo(69, 80)
      ..lineTo(69, 87)
      ..lineTo(31, 87)
      ..lineTo(31, 80)
      ..lineTo(46, 76)
      ..lineTo(46, 64)
      ..quadraticBezierTo(32, 60, 30, 45)
      ..close();
    canvas.drawShadow(cup, Colors.black, 7, true);
    canvas.drawPath(
      cup,
      Paint()
        ..shader = LinearGradient(
          colors: [
            color.withValues(alpha: .5),
            color,
            Color.lerp(color, Colors.white, .65)!,
            color,
            Color.lerp(color, Colors.black, .45)!,
          ],
          stops: const [0, .28, .45, .65, 1],
        ).createShader(const Rect.fromLTWH(26, 20, 48, 68)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(25, 16, 50, 7),
        const Radius.circular(3),
      ),
      Paint()..color = color,
    );
    canvas.drawLine(
      const Offset(37, 28),
      const Offset(40, 46),
      Paint()
        ..color = Colors.white.withValues(alpha: .45)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(28, 88, 44, 6),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFF242730),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PintorTrofeu oldDelegate) =>
      oldDelegate.color != color;
}
