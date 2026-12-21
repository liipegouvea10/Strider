import 'package:strider/l10n/texto_strider.dart';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../ui/emblema_boas_vindas.dart';
import '../ui/strider_ui.dart';
import 'dados_compartilhamento.dart';

/// Somente a arte exportável. Xadrez, seleção e controles ficam fora dela.
class CartaoAtividade extends StatelessWidget {
  const CartaoAtividade({
    super.key,
    required this.dados,
    required this.modelo,
    this.mapa,
  });
  final DadosCompartilhamento dados;
  final int modelo;
  final Uint8List? mapa;
  Widget marca({bool vertical = false, bool somenteNome = false}) {
    const nome = Text(
      'STRIDER',
      style: TextStyle(
        fontFamily: 'BarlowCondensed',
        fontFeatures: [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w700,
        fontStyle: FontStyle.italic,
        fontSize: 42,
        color: Colors.white,
        letterSpacing: 2,
      ),
    );
    if (somenteNome) return nome;
    return vertical
        ? const Column(
            mainAxisSize: MainAxisSize.min,
            children: [EmblemaBoasVindas(size: 72), nome],
          )
        : const FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [EmblemaBoasVindas(size: 52), SizedBox(width: 8), nome],
            ),
          );
  }

  Widget metrica(String nome, String valor, {bool pequena = false}) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: pequena ? 98 : 308,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: TextoStrider(
            nome,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: pequena ? 15 : 25,
              color: const Color(0xFFE5E5E5),
              shadows: const [Shadow(blurRadius: 5, color: Colors.black)],
            ),
          ),
        ),
      ),
      const SizedBox(height: 2),
      SizedBox(
        width: pequena ? 98 : 308,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            valor,
            style: StriderUI.metricaCorrida.copyWith(
              fontSize: pequena ? 23 : 43,
              color: Colors.white,
              shadows: const [
                Shadow(
                  blurRadius: 6,
                  color: Colors.black,
                  offset: Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: SizedBox(
      width: 360,
      height: 640,
      child: DefaultTextStyle(
        style: const TextStyle(
          fontFamily: 'BarlowCondensed',
          fontFeatures: [FontFeature.tabularFigures()],
          decoration: TextDecoration.none,
        ),
        child: modelo == 2
            ? ColoredBox(
                color: const Color(0xFF080808),
                child: Column(
                  children: [
                    SizedBox(
                      height: 420,
                      width: 360,
                      child: mapa == null
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: TextoStrider(
                                  'Mapa indisponível para esta atividade',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 18,
                                  ),
                                ),
                              ),
                            )
                          : Image.memory(
                              mapa!,
                              fit: BoxFit.fill,
                              gaplessPlayback: true,
                            ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Text(
                              dados.titulo,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            marca(),
                            const Divider(color: Colors.white24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                metrica(
                                  'Distância',
                                  dados.distancia,
                                  pequena: true,
                                ),
                                metrica(
                                  dados.rotuloRitmo,
                                  dados.ritmo,
                                  pequena: true,
                                ),
                                metrica('Tempo', dados.tempo, pequena: true),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 28,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    if (modelo == 0) marca(vertical: true),
                    if (modelo == 3) marca(somenteNome: true),
                    metrica('Distância', dados.distancia),
                    metrica(dados.rotuloRitmo, dados.ritmo),
                    metrica('Tempo', dados.tempo),
                    if (modelo == 0 || modelo == 3)
                      metrica('Cal', dados.calorias),
                    if (modelo == 1)
                      SizedBox(
                        height: 170,
                        width: 270,
                        child: dados.pontos.length < 2
                            ? const Center(
                                child: TextoStrider(
                                  'Traçado não registrado',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 15,
                                  ),
                                ),
                              )
                            : CustomPaint(
                                painter: TracadoAdesivo(
                                  dados.pontos,
                                  inicios: dados.inicios,
                                ),
                              ),
                      ),
                    if (modelo == 1) marca(),
                  ],
                ),
              ),
      ),
    ),
  );
}

class TracadoAdesivo extends CustomPainter {
  TracadoAdesivo(this.pontos, {this.inicios = const {}});
  final Set<int> inicios;
  final List<Offset> pontos;
  @override
  void paint(Canvas canvas, Size size) {
    if (pontos.length < 2) return;
    final minX = pontos.map((p) => p.dx).reduce(math.min),
        maxX = pontos.map((p) => p.dx).reduce(math.max);
    final minY = pontos.map((p) => p.dy).reduce(math.min),
        maxY = pontos.map((p) => p.dy).reduce(math.max);
    final scale = math.min(
      (size.width - 30) / math.max(maxX - minX, 1e-9),
      (size.height - 30) / math.max(maxY - minY, 1e-9),
    );
    final center = Offset((minX + maxX) / 2, (minY + maxY) / 2);
    final path = Path();
    for (var i = 0; i < pontos.length; i++) {
      final p = (pontos[i] - center) * scale + size.center(Offset.zero);
      if (i == 0 || inicios.contains(i)) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    for (final layer in [
      (14.0, StriderUI.activeText.withValues(alpha: .18)),
      (5.0, StriderUI.activeText),
    ]) {
      final paint = Paint()
        ..color = layer.$2
        ..style = PaintingStyle.stroke
        ..strokeWidth = layer.$1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (layer.$1 > 5) {
        paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant TracadoAdesivo oldDelegate) =>
      oldDelegate.pontos != pontos || oldDelegate.inicios != inicios;
}

class XadrezTransparencia extends CustomPainter {
  const XadrezTransparencia();
  @override
  void paint(Canvas canvas, Size size) {
    for (var y = 0; y < size.height; y += 18) {
      for (var x = 0; x < size.width; x += 18) {
        canvas.drawRect(
          Rect.fromLTWH(x.toDouble(), y.toDouble(), 18, 18),
          Paint()
            ..color = (x ~/ 18 + y ~/ 18).isEven
                ? const Color(0xFF181818)
                : const Color(0xFF222222),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
