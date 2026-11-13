import 'package:flutter/material.dart';
import '../servico_social.dart';
import 'strider_ui.dart';

const metasApostador = [500, 1000, 5000, 10000, 20000, 50000, 100000, 200000];
const nomesApostador = [
  'Gosto pelo Risco',
  'Cartada Inicial',
  'Sangue Frio',
  'Tubarão do Asfalto',
  'High Stakes',
  'All-In',
  'Magnata dos Duelos',
  'A Banca',
];

class PrateleiraApostador extends StatefulWidget {
  const PrateleiraApostador({
    super.key,
    this.visitante = false,
    this.revisao = 0,
  });
  final bool visitante;
  final int revisao;
  @override
  State<PrateleiraApostador> createState() => _PrateleiraApostadorState();
}

class _PrateleiraApostadorState extends State<PrateleiraApostador> {
  int total = 0;
  bool loading = false;
  String? erro;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant PrateleiraApostador old) {
    super.didUpdateWidget(old);
    if (old.revisao != widget.revisao || old.visitante != widget.visitante) {
      load();
    }
  }

  Future<void> load() async {
    if (widget.visitante) {
      setState(() => total = 0);
      return;
    }
    setState(() {
      loading = true;
      erro = null;
    });
    try {
      final data = await ServicoSocial.instance.client.rpc(
        'strider_wager_progress',
      );
      if (mounted) setState(() => total = (data['total'] as num).toInt());
    } catch (_) {
      if (mounted) {
        setState(() => erro = 'Não foi possível atualizar as conquistas.');
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const Expanded(
            child: Text(
              'APOSTADOR',
              style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2),
            ),
          ),
          IconButton(
            onPressed: loading ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      Text(
        widget.visitante
            ? 'Entre para salvar suas conquistas.'
            : '$total moedas em duelos confirmados',
        style: const TextStyle(color: Colors.white60),
      ),
      const Text(
        'Moedas virtuais. Convites cancelados antes do aceite não contam.',
        style: TextStyle(fontSize: 11, color: Colors.white54),
      ),
      if (loading) const LinearProgressIndicator(),
      if (erro != null)
        Text(erro!, style: const TextStyle(color: Colors.amber)),
      const SizedBox(height: 12),
      ...List.generate(8, (i) {
        final unlocked = total >= metasApostador[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PremiumCard(
            accent: unlocked ? Colors.amber : Colors.white24,
            child: Row(
              children: [
                CustomPaint(
                  size: const Size(64, 64),
                  painter: PintorApostador(i, unlocked),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nomesApostador[i],
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: unlocked ? Colors.white : Colors.white54,
                        ),
                      ),
                      Text(
                        i == 7
                            ? 'Afinal, a banca sempre vence'
                            : '${metasApostador[i]} moedas acumuladas',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  unlocked ? Icons.check_circle : Icons.lock_outline,
                  color: unlocked ? Colors.amber : Colors.white30,
                ),
              ],
            ),
          ),
        );
      }),
      const SizedBox(height: 24),
    ],
  );
}

class PintorApostador extends CustomPainter {
  const PintorApostador(this.nivel, this.unlocked);
  final int nivel;
  final bool unlocked;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64);
    final color = unlocked
        ? [
            const Color(0xFFCD7F32),
            const Color(0xFFCED9E3),
            Colors.cyan,
            Colors.blueGrey,
            Colors.amber,
            Colors.deepOrange,
            Colors.lightBlueAccent,
            Colors.redAccent,
          ][nivel]
        : Colors.grey;
    final paint = Paint()
      ..shader = LinearGradient(
        colors: [
          color.withValues(alpha: unlocked ? 1 : .25),
          const Color(0xFF18181C),
        ],
      ).createShader(const Rect.fromLTWH(0, 0, 64, 64));
    if (nivel == 0 || nivel == 1 || nivel == 5) {
      for (var j = 0; j < 3; j++) {
        canvas.drawOval(Rect.fromLTWH(10 + j * 7, 34 - j * 8, 33, 17), paint);
      }
    } else if (nivel == 2) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(13, 13, 38, 38),
          const Radius.circular(9),
        ),
        paint,
      );
      for (final p in [
        const Offset(23, 23),
        const Offset(32, 32),
        const Offset(41, 41),
      ]) {
        canvas.drawCircle(p, 3, Paint()..color = Colors.white70);
      }
    } else if (nivel == 3) {
      canvas.drawPath(
        Path()
          ..moveTo(10, 49)
          ..quadraticBezierTo(33, 39, 39, 12)
          ..quadraticBezierTo(47, 25, 52, 49)
          ..close(),
        paint,
      );
      canvas.drawLine(
        const Offset(5, 53),
        const Offset(59, 53),
        Paint()
          ..color = color
          ..strokeWidth = 3,
      );
    } else if (nivel == 4) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(7, 23, 50, 31),
          const Radius.circular(5),
        ),
        paint,
      );
      canvas.drawRect(
        const Rect.fromLTWH(23, 15, 18, 8),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      for (var j = 0; j < 4; j++) {
        canvas.drawCircle(
          Offset(15 + j * 10, 24),
          6,
          Paint()..color = Colors.amber,
        );
      }
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(32, 6)
          ..lineTo(55, 19)
          ..lineTo(49, 46)
          ..lineTo(32, 59)
          ..lineTo(15, 46)
          ..lineTo(9, 19)
          ..close(),
        paint,
      );
      canvas.drawPath(
        Path()
          ..moveTo(19, 27)
          ..lineTo(17, 16)
          ..lineTo(26, 21)
          ..lineTo(32, 12)
          ..lineTo(38, 21)
          ..lineTo(47, 16)
          ..lineTo(45, 27)
          ..close(),
        Paint()..color = color,
      );
    }
    if (nivel == 5) {
      canvas.drawPath(
        Path()
          ..moveTo(20, 34)
          ..quadraticBezierTo(6, 15, 28, 6)
          ..quadraticBezierTo(22, 23, 36, 14)
          ..quadraticBezierTo(56, 26, 43, 38)
          ..close(),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PintorApostador old) =>
      old.nivel != nivel || old.unlocked != unlocked;
}
