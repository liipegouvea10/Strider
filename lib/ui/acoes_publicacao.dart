import 'package:strider/l10n/texto_strider.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'cores_strider.dart';

import 'feedback_strider.dart';

const _realce = verdeStrider;
const _legenda = Color(0xFFC2C2C2);
const _tipografia = TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontSize: 13,
  fontWeight: FontWeight.w600,
  letterSpacing: .35,
  fontFeatures: [FontFeature.tabularFigures()],
);

class AcoesPublicacao extends StatelessWidget {
  const AcoesPublicacao({
    super.key,
    required this.curtido,
    required this.curtidas,
    required this.comentarios,
    required this.onCurtir,
    required this.onCurtidas,
    required this.onComentarios,
    this.onCompartilhar,
  });

  final bool curtido;
  final String curtidas, comentarios;
  final VoidCallback? onCurtir, onCurtidas, onCompartilhar;
  final VoidCallback onComentarios;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: LayoutBuilder(
      builder: (context, box) {
        const espaco = 4.0;
        final total = onCompartilhar == null ? 2 : 3;
        final larguraMinima = MediaQuery.textScalerOf(context).scale(96);
        final colunas = ((box.maxWidth + espaco) / (larguraMinima + espaco))
            .floor()
            .clamp(1, total);
        final largura = (box.maxWidth - (colunas - 1) * espaco) / colunas;
        return Wrap(
          spacing: espaco,
          runSpacing: 4,
          children: [
            SizedBox(
              width: largura,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: curtido ? 'Descurtir' : 'Curtir',
                    isSelected: curtido,
                    padding: EdgeInsets.zero,
                    onPressed: onCurtir,
                    icon: _IconeCurtida(curtido: curtido),
                  ),
                  Semantics(
                    label: mensagemStrider(context, 'Ver quem curtiu'),
                    button: true,
                    child: TextButton(
                      onPressed: onCurtidas,
                      style: _estiloLegenda(curtido ? _realce : _legenda),
                      child: Text(
                        curtidas,
                        textAlign: TextAlign.center,
                        style: _tipografia,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: largura,
              child: _AcaoComIcone(
                tipo: _TipoAcao.comentar,
                legenda: comentarios,
                onPressed: onComentarios,
              ),
            ),
            if (onCompartilhar != null)
              SizedBox(
                width: largura,
                child: _AcaoComIcone(
                  tipo: _TipoAcao.compartilhar,
                  legenda: 'Compartilhar',
                  onPressed: onCompartilhar!,
                ),
              ),
          ],
        );
      },
    ),
  );
}

ButtonStyle _estiloLegenda(Color cor) => TextButton.styleFrom(
  foregroundColor: cor,
  padding: EdgeInsets.zero,
  minimumSize: const Size(0, 48),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

enum _TipoAcao { curtir, comentar, compartilhar }

class _AcaoComIcone extends StatelessWidget {
  const _AcaoComIcone({
    required this.tipo,
    required this.legenda,
    required this.onPressed,
  });

  final _TipoAcao tipo;
  final String legenda;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: _estiloLegenda(_legenda),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(size: const Size.square(48), painter: _AcaoEmRelevo(tipo)),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            heightFactor: 1,
            child: TextoStrider(
              legenda,
              textAlign: TextAlign.center,
              style: _tipografia,
            ),
          ),
        ),
      ],
    ),
  );
}

class _IconeCurtida extends StatelessWidget {
  const _IconeCurtida({required this.curtido});

  final bool curtido;

  @override
  Widget build(BuildContext context) {
    final reduzir = reduzirAnimacoes(context);
    final alvo = curtido ? 1.0 : 0.0;
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        key: ValueKey(reduzir),
        tween: Tween(begin: alvo, end: alvo),
        duration: reduzir
            ? Duration.zero
            : Duration(milliseconds: curtido ? 690 : 180),
        builder: (_, progresso, _) => CustomPaint(
          size: const Size.square(48),
          painter: _AcaoEmRelevo(
            _TipoAcao.curtir,
            progresso: progresso,
            celebrar: curtido && !reduzir,
          ),
        ),
      ),
    );
  }
}

class _AcaoEmRelevo extends CustomPainter {
  const _AcaoEmRelevo(this.tipo, {this.progresso = 0, this.celebrar = false});

  final _TipoAcao tipo;
  final double progresso;
  final bool celebrar;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48, size.height / 48);
    const centro = Offset(24, 24);
    final fase = const Interval(.30, 1).transform(progresso);
    final preenchimento = celebrar
        ? const Interval(
            .12,
            .68,
            curve: Curves.easeOutCubic,
          ).transform(progresso)
        : progresso;
    final selecionado = preenchimento > 0;
    if (celebrar && fase > 0 && fase < 1) _brilhos(canvas, centro, fase);

    final escala = celebrar ? _escala(progresso) : 1.0;
    canvas.save();
    canvas.translate(centro.dx, centro.dy);
    canvas.scale(escala);
    canvas.translate(-centro.dx, -centro.dy);
    _base(canvas, selecionado);
    canvas.translate(8, 7);

    final glifo = _glifo();
    const area = Rect.fromLTWH(6, 6, 20, 22);
    final traco = _traco(1.55, Colors.white)
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: selecionado
            ? const [Color(0xFF9DF9C7), _realce, Color(0xFF16B666)]
            : const [Color(0xFFF5F5F5), Color(0xFFB6B6B6), Color(0xFF7F7F7F)],
      ).createShader(area);
    canvas.drawPath(
      glifo.shift(const Offset(0, 1.7)),
      _traco(2.5, const Color(0xE4101010)),
    );
    if (tipo != _TipoAcao.compartilhar) {
      canvas.drawPath(glifo, Paint()..color = const Color(0xFF1A1A1A));
    }
    if (selecionado) _preencher(canvas, glifo, area, preenchimento);
    canvas.drawPath(glifo, traco);
    if (tipo == _TipoAcao.comentar) {
      final tinta = Paint()..color = const Color(0xFFCDCDCD);
      for (final x in [12.0, 16.0, 20.0]) {
        canvas.drawCircle(Offset(x, 14.9), 1.05, tinta);
      }
    }
    canvas.restore();
  }

  double _escala(double t) {
    if (t < .2) return 1 - .10 * math.sin(t / .2 * math.pi);
    if (t < .86) return 1 + .11 * math.sin((t - .2) / .66 * math.pi);
    return 1;
  }

  void _base(Canvas canvas, bool selecionado) {
    const area = Rect.fromLTWH(5, 5, 38, 36);
    final placa = RRect.fromRectAndRadius(area, const Radius.circular(12));
    canvas.drawRRect(
      placa.shift(const Offset(0, 3)),
      Paint()
        ..color = selecionado
            ? const Color(0xFF1C1C1C)
            : const Color(0xFF111111),
    );
    canvas.drawRRect(
      placa,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: selecionado
              ? const [Color(0xFF444444), Color(0xFF242424), Color(0xFF191919)]
              : const [Color(0xFF343434), Color(0xFF232323), Color(0xFF1C1C1C)],
        ).createShader(area),
    );
    canvas.drawRRect(
      placa,
      _traco(
        .85,
        selecionado ? const Color(0xFF7F7F7F) : const Color(0xFF535353),
      ),
    );
    canvas.drawLine(
      const Offset(16, 6.3),
      const Offset(30, 6.3),
      _traco(
        .8,
        selecionado ? const Color(0x99CECECE) : const Color(0x50A2A2A2),
      ),
    );
  }

  Path _glifo() => switch (tipo) {
    _TipoAcao.curtir =>
      Path()
        ..moveTo(16, 26)
        ..cubicTo(14, 24, 5.8, 18.5, 5.8, 12.2)
        ..cubicTo(5.8, 6.7, 12.3, 4.8, 16, 9.3)
        ..cubicTo(19.7, 4.8, 26.2, 6.7, 26.2, 12.2)
        ..cubicTo(26.2, 18.5, 18, 24, 16, 26)
        ..close(),
    _TipoAcao.comentar =>
      Path()
        ..moveTo(10, 23)
        ..quadraticBezierTo(6.1, 23, 6.1, 19)
        ..lineTo(6.1, 10)
        ..quadraticBezierTo(6.1, 6.9, 9.5, 6.9)
        ..lineTo(22.5, 6.9)
        ..quadraticBezierTo(25.9, 6.9, 25.9, 10)
        ..lineTo(25.9, 19)
        ..quadraticBezierTo(25.9, 22.6, 22.3, 22.6)
        ..lineTo(16, 22.6)
        ..lineTo(11.7, 26.5)
        ..lineTo(11.7, 23)
        ..close(),
    _TipoAcao.compartilhar =>
      Path()
        ..moveTo(11.6, 13)
        ..lineTo(8.2, 13)
        ..quadraticBezierTo(6.7, 13, 6.7, 14.7)
        ..lineTo(6.7, 24.5)
        ..quadraticBezierTo(6.7, 26.2, 8.5, 26.2)
        ..lineTo(23.5, 26.2)
        ..quadraticBezierTo(25.3, 26.2, 25.3, 24.5)
        ..lineTo(25.3, 14.7)
        ..quadraticBezierTo(25.3, 13, 23.8, 13)
        ..lineTo(20.4, 13)
        ..moveTo(16, 18)
        ..lineTo(16, 5.7)
        ..moveTo(11.8, 10)
        ..lineTo(16, 5.7)
        ..lineTo(20.2, 10),
  };

  void _preencher(Canvas canvas, Path glifo, Rect area, double preenchimento) {
    final nivel = 28 - 23 * preenchimento;
    final liquido = Path()
      ..moveTo(4, nivel)
      ..quadraticBezierTo(9, nivel - 2.6, 16, nivel)
      ..quadraticBezierTo(22, nivel + 2.6, 28, nivel - .8)
      ..lineTo(28, 29)
      ..lineTo(4, 29)
      ..close();
    canvas.save();
    canvas.clipPath(glifo);
    canvas.drawPath(
      liquido,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6BF6AD), _realce, Color(0xFF0D914E)],
          stops: [0, .43, 1],
        ).createShader(area),
    );
    canvas.restore();
  }

  void _brilhos(Canvas canvas, Offset centro, double fase) {
    canvas.drawCircle(
      centro,
      15 + 8.7 * Curves.easeOut.transform(fase),
      _traco(1.1, _realce.withValues(alpha: .48 * (1 - fase))),
    );
    final tinta = _traco(
      1.27,
      _realce.withValues(alpha: .88 * math.sin(math.pi * fase)),
    );
    for (var i = 0; i < 6; i++) {
      final angulo = -math.pi / 2 + i * math.pi / 3;
      final direcao = Offset(math.cos(angulo), math.sin(angulo));
      final ponto = centro + direcao * (17 + 7 * fase);
      canvas.drawLine(ponto - direcao * 1.3, ponto + direcao * 1.3, tinta);
    }
  }

  Paint _traco(double largura, Color cor) => Paint()
    ..color = cor
    ..strokeWidth = largura
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;

  @override
  bool shouldRepaint(_AcaoEmRelevo anterior) =>
      tipo != anterior.tipo ||
      progresso != anterior.progresso ||
      celebrar != anterior.celebrar;
}
