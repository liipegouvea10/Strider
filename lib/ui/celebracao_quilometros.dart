import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../l10n/texto_strider.dart';
import '../modelos/marcos_quilometro.dart';

/// Local overlay only. No routes, GPS subscriptions, audio, or recording timers.
class CelebracaoQuilometros extends StatefulWidget {
  const CelebracaoQuilometros({
    super.key,
    required this.corridaId,
    required this.distanciaKm,
    required this.ativa,
    required this.segundos,
    this.recuperado = 0,
    this.telaVisivel = true,
  });

  final String? corridaId;
  final double distanciaKm;
  final bool ativa, telaVisivel;
  final int segundos, recuperado;

  @override
  State<CelebracaoQuilometros> createState() => _CelebracaoQuilometrosState();
}

class _CelebracaoQuilometrosState extends State<CelebracaoQuilometros>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _animacao;
  late MarcosQuilometro _marcos;
  int? _km;
  bool _primeiroPlano = true;
  bool _retornando = false;
  bool get _liberada =>
      widget.corridaId != null &&
      widget.ativa &&
      widget.telaVisivel &&
      _primeiroPlano;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final ciclo = WidgetsBinding.instance.lifecycleState;
    _primeiroPlano = ciclo == null || ciclo == AppLifecycleState.resumed;
    _marcos = MarcosQuilometro(recuperado: widget.recuperado);
    _animacao =
        AnimationController(
          vsync: this,
          animationBehavior: AnimationBehavior.preserve,
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() => _km = null);
            _agendarProximo();
          }
        });
    _sincronizar();
  }

  @override
  void didUpdateWidget(CelebracaoQuilometros oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.corridaId != widget.corridaId) {
      _animacao.stop();
      _km = null;
      _marcos = MarcosQuilometro(recuperado: widget.recuperado);
    }
    _sincronizar();
  }

  void _sincronizar() {
    if (widget.corridaId == null) return;
    _marcos.observar(widget.distanciaKm);
    if (!widget.ativa) {
      _animacao.stop();
      _km = null;
      _marcos.descartarPendentes();
    } else if (!_liberada) {
      _animacao.stop();
      _km = null;
      _marcos.manterApenasUltimo();
    } else {
      _agendarProximo();
    }
  }

  void _agendarProximo() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_liberada || _km != null) return;
      // Background GPS updates can rebuild the widget only on the first frame
      // after resume. Collapse the backlog here, after that rebuild.
      if (_retornando) {
        _marcos.manterApenasUltimo();
        _retornando = false;
      }
      final km = _marcos.retirar();
      if (km == null) return;
      setState(() => _km = km);
      _animacao.duration = Duration(
        milliseconds: marcoQuilometroEspecial(km) ? 4600 : 3800,
      );
      _animacao.forward(from: 0);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    setState(() {
      _primeiroPlano = state == AppLifecycleState.resumed;
      if (!_primeiroPlano) _retornando = true;
      if (_primeiroPlano) _marcos.manterApenasUltimo();
      _sincronizar();
    });
  }

  void _fechar() {
    _animacao.stop();
    setState(() => _km = null);
    _agendarProximo();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _animacao.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final km = _km;
    if (km == null || !_liberada) return const SizedBox.shrink();
    final incentivo = incentivoQuilometro(km);
    final especial = marcoQuilometroEspecial(km);
    final reduzir = MediaQuery.disableAnimationsOf(context);
    final titulo = mensagemStrider(context, incentivo.titulo);
    final apoio = mensagemStrider(context, incentivo.apoio);
    final tempo =
        '${widget.segundos ~/ 60}:'
        '${(widget.segundos % 60).toString().padLeft(2, '0')}';
    return AnimatedBuilder(
      animation: _animacao,
      builder: (context, _) {
        final t = _animacao.value;
        final opacidade = reduzir
            ? 1.0
            : (t / .08).clamp(0.0, 1.0) * ((1 - t) / .14).clamp(0.0, 1.0);
        final montagem = reduzir
            ? 1.0
            : const Interval(.04, .42, curve: Curves.easeOutCubic).transform(t);
        final texto = reduzir
            ? 1.0
            : const Interval(.28, .44, curve: Curves.easeOutCubic).transform(t);
        return Semantics(
          liveRegion: true,
          label:
              '$km ${mensagemStrider(context, km == 1 ? 'quilômetro' : 'quilômetros')}. $titulo. $apoio',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _fechar,
            child: Opacity(
              opacity: opacidade,
              child: RepaintBoundary(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(painter: _FundoMarco(especial: especial)),
                    SafeArea(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final selo = math.min(
                            math.min(box.maxWidth, 390.0) - 28,
                            box.maxHeight * .48,
                          );
                          return Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(
                                width: math.min(box.maxWidth, 390.0),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 18,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const SizedBox(height: 28),
                                      const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.directions_run_rounded,
                                            color: Color(0xFF27ED81),
                                            size: 23,
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            'STRIDER',
                                            style: TextStyle(
                                              fontFamily: 'PlusJakartaSans',
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 3,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Transform(
                                        alignment: Alignment.center,
                                        transform: Matrix4.identity()
                                          ..setEntry(3, 2, .001)
                                          ..rotateY(-.30 * (1 - montagem))
                                          ..scaleByDouble(
                                            .78 + .22 * montagem,
                                            .78 + .22 * montagem,
                                            1,
                                            1,
                                          ),
                                        child: SizedBox.square(
                                          dimension: selo,
                                          child: CustomPaint(
                                            painter: _SeloQuilometro(
                                              km: km,
                                              montagem: montagem,
                                              especial: especial,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      Opacity(
                                        opacity: texto,
                                        child: Transform.translate(
                                          offset: Offset(0, 18 * (1 - texto)),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment:
                                                MainAxisAlignment.start,
                                            children: [
                                              if (especial) ...[
                                                const TextoStrider(
                                                  'MARCO ESPECIAL',
                                                  style: TextStyle(
                                                    fontFamily:
                                                        'PlusJakartaSans',
                                                    color: Color(0xFF5DF3A0),
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 10,
                                                    letterSpacing: 2,
                                                  ),
                                                ),
                                                const SizedBox(height: 9),
                                              ],
                                              FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: SizedBox(
                                                  width: math.max(
                                                    220,
                                                    math.min(
                                                          box.maxWidth,
                                                          390,
                                                        ) -
                                                        48,
                                                  ),
                                                  child: Text.rich(
                                                    TextSpan(
                                                      children: [
                                                        TextSpan(
                                                          text: titulo
                                                              .split('\n')
                                                              .first,
                                                        ),
                                                        if (titulo.contains(
                                                          '\n',
                                                        ))
                                                          TextSpan(
                                                            text:
                                                                '\n${titulo.split('\n').skip(1).join('\n')}',
                                                            style:
                                                                const TextStyle(
                                                                  color: Color(
                                                                    0xFF5DF3A0,
                                                                  ),
                                                                ),
                                                          ),
                                                      ],
                                                    ),
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      fontFamily:
                                                          'PlusJakartaSans',
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 28,
                                                      height: 1.18,
                                                      letterSpacing: -.9,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              Text(
                                                apoio,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  fontFamily: 'PlusJakartaSans',
                                                  fontSize: 14,
                                                  height: 1.5,
                                                  color: Color(0xFFC3D5C9),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 42),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const Icon(
                                            Icons.circle,
                                            size: 5,
                                            color: Color(0xFF27ED81),
                                          ),
                                          const SizedBox(width: 6),
                                          const Flexible(
                                            child: TextoStrider(
                                              'Corrida em andamento',
                                              style: TextStyle(
                                                fontFamily: 'PlusJakartaSans',
                                                color: Color(0xFFB0C4B7),
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            ' · $tempo',
                                            style: const TextStyle(
                                              fontFamily: 'PlusJakartaSans',
                                              color: Color(0xFFD6E0D9),
                                              fontSize: 10,
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 28),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    SafeArea(
                      child: Align(
                        alignment: Alignment.topRight,
                        child: IconButton(
                          tooltip: mensagemStrider(context, 'Voltar à corrida'),
                          onPressed: _fechar,
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Color(0xFFB0C4B7),
                            size: 21,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FundoMarco extends CustomPainter {
  const _FundoMarco({required this.especial});
  final bool especial;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(.18, -.24),
          radius: .8,
          colors: [
            especial ? const Color(0xFF176D35) : const Color(0xFF124E2A),
            const Color(0xFF0B2B18),
            const Color(0xFF030806),
            const Color(0xFF020303),
          ],
          stops: const [0, .25, .59, .83],
        ).createShader(rect),
    );
    canvas.save();
    canvas.translate(size.width * .45, size.height * .4);
    canvas.rotate(.48);
    for (final x in [-size.width * .8, size.width * .38]) {
      final faixa = Rect.fromLTWH(
        x,
        -size.height,
        size.width * .34,
        size.height * 2,
      );
      canvas.drawRect(
        faixa,
        Paint()
          ..shader = const LinearGradient(
            colors: [
              Colors.transparent,
              Color(0xB3000000),
              Color(0x66000000),
              Colors.transparent,
            ],
          ).createShader(faixa),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FundoMarco oldDelegate) =>
      oldDelegate.especial != especial;
}

class _SeloQuilometro extends CustomPainter {
  const _SeloQuilometro({
    required this.km,
    required this.montagem,
    required this.especial,
  });
  final int km;
  final double montagem;
  final bool especial;
  static const verde = Color(0xFF27ED81);

  // The exact, approved rounded numeral from the preview, kept as vector paths.
  Path get _um => Path()
    ..moveTo(111, 101)
    ..lineTo(156, 62)
    ..quadraticBezierTo(159, 59, 164, 59)
    ..lineTo(186, 59)
    ..quadraticBezierTo(192, 59, 192, 65)
    ..lineTo(192, 211)
    ..lineTo(211, 211)
    ..quadraticBezierTo(216, 211, 216, 216)
    ..lineTo(216, 236)
    ..quadraticBezierTo(216, 241, 211, 241)
    ..lineTo(108, 241)
    ..quadraticBezierTo(103, 241, 103, 236)
    ..lineTo(103, 216)
    ..quadraticBezierTo(103, 211, 108, 211)
    ..lineTo(146, 211)
    ..lineTo(146, 117)
    ..lineTo(121, 137)
    ..quadraticBezierTo(117, 140, 114, 136)
    ..lineTo(100, 118)
    ..quadraticBezierTo(97, 114, 101, 110)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final escala = math.min(size.width / 320, size.height / 340);
    canvas.translate(
      (size.width - 320 * escala) / 2,
      (size.height - 340 * escala) / 2,
    );
    canvas.scale(escala);
    final circulo = Rect.fromCircle(
      center: const Offset(160, 163),
      radius: 139,
    );
    canvas.drawCircle(
      const Offset(160, 163),
      139,
      Paint()
        ..color = verde.withValues(alpha: .12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final arco = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = especial ? 3.2 : 2.4
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        colors: [
          Color(0x1027ED81),
          verde,
          Color(0xFFD5FFE6),
          Color(0x1027ED81),
        ],
      ).createShader(circulo);
    canvas.drawArc(circulo, -2.18, math.pi * 1.52 * montagem, false, arco);
    canvas.drawArc(
      circulo.deflate(12),
      .6 - .6 * (1 - montagem),
      .78 * montagem,
      false,
      Paint()
        ..color = const Color(0xFF63FBA2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8,
    );
    if (especial) {
      for (var i = 0; i < 12; i++) {
        final angulo = i * math.pi / 6;
        final a = Offset(
          160 + math.cos(angulo) * 150,
          163 + math.sin(angulo) * 150,
        );
        final b = Offset(
          160 + math.cos(angulo) * 155,
          163 + math.sin(angulo) * 155,
        );
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = verde.withValues(alpha: montagem * .6)
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    final posicao = Offset(
      160 + 139 * math.cos(-2.54),
      163 + 139 * math.sin(-2.54),
    );
    canvas.drawCircle(
      posicao,
      9,
      Paint()..color = verde.withValues(alpha: .12 * montagem),
    );
    canvas.drawCircle(
      posicao,
      4,
      Paint()..color = const Color(0xFFBDFFD6).withValues(alpha: montagem),
    );

    final digitos = km.toString();
    final larguras = <double>[];
    for (final digito in digitos.split('')) {
      final medida = TextPainter(
        text: TextSpan(
          text: digito,
          style: const TextStyle(
            fontFamily: 'Montserrat',
            fontWeight: FontWeight.w900,
            fontSize: 240,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      larguras.add(digito == '1' ? 124 : medida.width);
      medida.dispose();
    }
    final largura = larguras.fold(0.0, (a, b) => a + b);
    final fator = math.min(1.0, 230 / largura);
    void desenharNumero(Paint tinta) {
      if (km == 1) {
        canvas.drawPath(_um, tinta);
      } else {
        canvas.save();
        canvas.translate(160 - largura * fator / 2, 150 * (1 - fator));
        canvas.scale(fator);
        var x = 0.0;
        for (var i = 0; i < digitos.length; i++) {
          if (digitos[i] == '1') {
            canvas.save();
            canvas.translate(x - 96, 0);
            canvas.drawPath(_um, tinta);
            canvas.restore();
          } else {
            final texto = TextPainter(
              text: TextSpan(
                text: digitos[i],
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.w900,
                  fontSize: 240,
                  height: 1,
                  foreground: tinta,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            texto.paint(canvas, Offset(x, 30));
            texto.dispose();
          }
          x += larguras[i];
        }
        canvas.restore();
      }
    }

    final montado = montagem >= 1;
    for (var faixa = 0; faixa < (montado ? 1 : 3); faixa++) {
      final progresso = ((montagem - faixa * .10) / (1 - faixa * .10)).clamp(
        0.0,
        1.0,
      );
      canvas.save();
      final deslocamento = 1 - progresso;
      canvas.translate(
        (faixa == 1 ? 35 : -24) * deslocamento,
        (faixa - 1) * 26 * deslocamento,
      );
      if (!montado) {
        canvas.clipRect(
          Rect.fromLTRB(
            0,
            faixa == 0
                ? 0
                : faixa == 1
                ? 128
                : 185,
            320,
            faixa == 0
                ? 128
                : faixa == 1
                ? 185
                : 260,
          ),
        );
      }
      for (var camada = 6; camada > 0; camada--) {
        canvas.save();
        canvas.translate(camada * .7, camada.toDouble());
        desenharNumero(
          Paint()
            ..color = Color.lerp(
              const Color(0xFF10291A),
              const Color(0xFF3E7854),
              (6 - camada) / 6,
            )!.withValues(alpha: progresso),
        );
        canvas.restore();
      }
      canvas.saveLayer(
        const Rect.fromLTWH(0, 0, 320, 340),
        Paint()..color = Colors.white.withValues(alpha: progresso),
      );
      desenharNumero(
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              Colors.white,
              Color(0xFFE2F5E8),
              Color(0xFFB5D6C1),
            ],
            stops: [0, .4, .72, 1],
          ).createShader(const Rect.fromLTWH(100, 59, 116, 182)),
      );
      canvas.restore();
      canvas.restore();
    }
    final unidade = TextPainter(
      text: TextSpan(
        text: 'KM',
        style: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 23,
          fontWeight: FontWeight.w800,
          letterSpacing: 7,
          color: const Color(0xFF5CF2A0).withValues(alpha: montagem),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    unidade.paint(canvas, Offset(160 - unidade.width / 2, 260));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SeloQuilometro oldDelegate) =>
      oldDelegate.km != km ||
      oldDelegate.montagem != montagem ||
      oldDelegate.especial != especial;
}
