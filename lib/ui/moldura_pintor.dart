part of 'moldura_premium.dart';

class _PintorMoldura extends CustomPainter {
  _PintorMoldura(this.estilo, this.relogio, this.diametro)
    : super(repaint: relogio);

  final EstiloMoldura estilo;
  final double diametro;
  final _RelogioMolduras? relogio;
  static const _volta = 2 * math.pi;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final lado = diametro;
    if (lado <= 0) return;
    final externo = size.shortestSide / 2;
    final raio = lado * .5 + (lado * .012).clamp(.65, 1.35);
    final limiteHalo = (raio / externo).clamp(.15, .94);
    final fase = (relogio?.fase ?? .32) * _volta;
    final compacto = lado < 58;
    final aro = Rect.fromCircle(center: centro, radius: raio);
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    final halo = Rect.fromCircle(center: centro, radius: externo);
    canvas.drawCircle(
      centro,
      externo,
      Paint()
        ..shader = RadialGradient(
          colors: [
            estilo.sombra.withValues(alpha: 0),
            estilo.sombra.withValues(alpha: 0),
            estilo.principal.withValues(alpha: compacto ? .14 : .17),
            estilo.sombra.withValues(alpha: 0),
          ],
          stops: [0, limiteHalo - .05, limiteHalo + .03, 1],
        ).createShader(halo),
    );

    switch (estilo.efeito) {
      case EfeitoMoldura.chamas:
        _chamas(canvas, centro, raio, lado, fase, compacto);
      case EfeitoMoldura.aura:
        _aura(canvas, centro, raio, lado, fase, compacto);
      case EfeitoMoldura.corrente:
        _corrente(canvas, centro, raio, lado, fase, compacto);
      case EfeitoMoldura.cristais:
        _cristais(canvas, centro, raio, lado, fase, compacto);
    }

    canvas.drawCircle(
      centro,
      raio - lado * .007,
      Paint()..color = const Color(0xFF141313),
    );
    canvas.drawCircle(
      centro,
      raio,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, lado * .018)
        ..shader = SweepGradient(
          transform: GradientRotation(fase),
          colors: [
            estilo.sombra,
            estilo.principal,
            estilo.luz,
            estilo.principal,
            estilo.sombra,
            estilo.principal,
            estilo.sombra,
          ],
          stops: const [0, .16, .28, .39, .62, .82, 1],
        ).createShader(aro),
    );
    canvas.restore();
  }

  Offset _direcao(double angulo) => Offset(math.cos(angulo), math.sin(angulo));

  void _chamas(
    Canvas canvas,
    Offset centro,
    double raio,
    double lado,
    double fase,
    bool compacto,
  ) {
    final quantidade = compacto ? 8 : 13;
    for (var i = 0; i < quantidade; i++) {
      final proporcao = i / (quantidade - 1);
      final angulo = -.5 * math.pi + (proporcao - .5) * 4.6;
      final normal = _direcao(angulo);
      final lateral = Offset(-normal.dy, normal.dx);
      final oscilacao = fase * (2 + i % 2) + i * 1.61;
      final alcance = compacto ? .027 : .055;
      final altura =
          lado *
          (alcance + (compacto ? .029 : .066) * math.sin(oscilacao).abs());
      final inicio = centro + normal * (raio - lado * .015);
      final ascendente = normal * .62 + const Offset(0, -.54);
      final fim =
          inicio +
          ascendente * altura +
          Offset(lado * .022 * math.cos(oscilacao), -lado * .008);
      final largura = lado * (.021 + .004 * (i % 3));

      Path chama(double escala) {
        final ponta = Offset.lerp(inicio, fim, escala)!;
        final larguraCamada = largura * escala;
        final curva = math.sin(oscilacao + .6) * larguraCamada;
        final desvio = Offset(curva * 1.35, 0) + lateral * curva;
        return Path()
          ..moveTo(
            inicio.dx - lateral.dx * larguraCamada,
            inicio.dy - lateral.dy * larguraCamada,
          )
          ..cubicTo(
            inicio.dx - lateral.dx * larguraCamada * 1.28,
            inicio.dy - lateral.dy * larguraCamada * 1.28,
            ponta.dx + desvio.dx,
            ponta.dy + desvio.dy,
            ponta.dx,
            ponta.dy,
          )
          ..cubicTo(
            ponta.dx + lateral.dx * larguraCamada * .9,
            ponta.dy + lateral.dy * larguraCamada * .9,
            inicio.dx + lateral.dx * larguraCamada * 1.12,
            inicio.dy + lateral.dy * larguraCamada * 1.12,
            inicio.dx + lateral.dx * larguraCamada,
            inicio.dy + lateral.dy * larguraCamada,
          )
          ..close();
      }

      canvas.drawPath(
        chama(1),
        Paint()
          ..shader = ui.Gradient.linear(
            inicio,
            fim,
            [
              estilo.luz.withValues(alpha: .86),
              estilo.principal.withValues(alpha: .78),
              estilo.sombra.withValues(alpha: .27),
            ],
            [0, .45, 1],
          ),
      );
      if (!compacto) {
        canvas.drawPath(
          chama(.62),
          Paint()
            ..shader = ui.Gradient.linear(inicio, fim, [
              estilo.luz.withValues(alpha: .75),
              estilo.principal.withValues(alpha: .05),
            ]),
        );
      }
    }
    if (!compacto) _particulas(canvas, centro, raio, lado, fase, 7);
  }

  void _aura(
    Canvas canvas,
    Offset centro,
    double raio,
    double lado,
    double fase,
    bool compacto,
  ) {
    final quantidade = compacto ? 6 : 12;
    for (var i = 0; i < quantidade; i++) {
      final angulo = -math.pi + i * math.pi / (quantidade - 1);
      final normal = _direcao(angulo);
      final lateral = Offset(-normal.dy, normal.dx);
      final pulso = fase * (1 + i % 2) + i * 1.16;
      final inicio = centro + normal * (raio - lado * .015);
      final fim =
          inicio +
          normal *
              (lado * ((compacto ? .045 : .085) + .025 * math.sin(pulso))) +
          Offset(lado * .022 * math.cos(pulso), -lado * .020);
      final dobra =
          lateral * (lado * (compacto ? .026 : .043) * math.sin(pulso + .7));
      final p1 = Offset.lerp(inicio, fim, .28)! + dobra;
      final p2 = Offset.lerp(inicio, fim, .72)! - dobra;
      final onda = Path()
        ..moveTo(inicio.dx, inicio.dy)
        ..cubicTo(p1.dx, p1.dy, p2.dx, p2.dy, fim.dx, fim.dy);
      final cor = Color.lerp(
        estilo.sombra,
        estilo.principal,
        .5 + .5 * math.sin(pulso),
      )!;
      canvas.drawPath(
        onda,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = lado * .026
          ..shader = ui.Gradient.linear(
            inicio,
            fim,
            [
              cor.withValues(alpha: .55),
              estilo.sombra.withValues(alpha: .15),
              estilo.sombra.withValues(alpha: 0),
            ],
            const [0, .56, 1],
          ),
      );
      canvas.drawPath(
        onda,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = math.max(.65, lado * .011)
          ..shader = ui.Gradient.linear(
            inicio,
            fim,
            [
              estilo.luz.withValues(alpha: .85),
              cor.withValues(alpha: .52),
              cor.withValues(alpha: 0),
            ],
            const [0, .56, 1],
          ),
      );
    }
    if (!compacto) _particulas(canvas, centro, raio, lado, fase, 8);
  }

  void _corrente(
    Canvas canvas,
    Offset centro,
    double raio,
    double lado,
    double fase,
    bool compacto,
  ) {
    for (var i = 0; i < (compacto ? 2 : 3); i++) {
      final distancia = raio + lado * (.023 + i * .018);
      final angulo = fase * (i.isEven ? 1 : -1) + i * 2.1 - .9;
      final trilho = Rect.fromCircle(center: centro, radius: distancia);
      final tinta = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(.65, lado * .013)
        ..shader = SweepGradient(
          transform: GradientRotation(angulo),
          colors: [
            estilo.principal.withValues(alpha: 0),
            estilo.principal.withValues(alpha: .68),
            estilo.luz,
            estilo.sombra.withValues(alpha: 0),
          ],
          stops: const [0, .15, .25, 1],
        ).createShader(trilho);
      canvas.drawArc(trilho, angulo, 1.58, false, tinta);
      final ponto = centro + _direcao(angulo + 1.58) * distancia;
      canvas.drawCircle(ponto, lado * .012, Paint()..color = estilo.luz);
    }
  }

  void _cristais(
    Canvas canvas,
    Offset centro,
    double raio,
    double lado,
    double fase,
    bool compacto,
  ) {
    _corrente(canvas, centro, raio, lado, -fase, true);
    final quantidade = compacto ? 4 : 8;
    for (var i = 0; i < quantidade; i++) {
      final angulo = i * _volta / quantidade + .24 + .13 * math.sin(fase);
      final pulso = .45 + .55 * math.pow(math.sin(fase + i * 1.8).abs(), 2);
      final ponto =
          centro + _direcao(angulo) * (raio + lado * (compacto ? .035 : .057));
      final altura = lado * (.012 + .009 * pulso);
      final largura = altura * .52;
      final brilho = Path()
        ..moveTo(ponto.dx, ponto.dy - altura)
        ..lineTo(ponto.dx + largura, ponto.dy)
        ..lineTo(ponto.dx, ponto.dy + altura)
        ..lineTo(ponto.dx - largura, ponto.dy)
        ..close();
      canvas.drawPath(
        brilho,
        Paint()..color = estilo.luz.withValues(alpha: pulso),
      );
    }
  }

  void _particulas(
    Canvas canvas,
    Offset centro,
    double raio,
    double lado,
    double fase,
    int quantidade,
  ) {
    final tinta = Paint();
    for (var i = 0; i < quantidade; i++) {
      final passo = (fase / _volta * (1 + i % 2) + i * .618) % 1;
      final angulo = -math.pi + (i + .5) * math.pi / quantidade;
      final ponto =
          centro +
          _direcao(angulo + .08 * math.sin(passo * _volta)) *
              (raio + lado * (.035 + .029 * passo));
      final opacidade = math.sin(passo * math.pi) * .71;
      canvas.drawCircle(
        ponto,
        lado * (.004 + .002 * (i % 3)),
        tinta..color = estilo.luz.withValues(alpha: opacidade),
      );
    }
  }

  @override
  bool shouldRepaint(_PintorMoldura oldDelegate) =>
      estilo != oldDelegate.estilo ||
      relogio != oldDelegate.relogio ||
      diametro != oldDelegate.diametro;
}
