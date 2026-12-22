part of 'feedback_strider.dart';

const _realceConclusao = verdeStrider;
const _tamanhoSelo = Size(152, 142);

class TreinoConcluido extends StatelessWidget {
  const TreinoConcluido({
    super.key,
    required this.km,
    required this.tempo,
    required this.pace,
    this.kcal = '—',
    this.motivacao,
    this.rotuloRitmo = 'Pace médio',
    this.onCompartilhar,
    this.recordes = const [],
    this.onAbrirRecordes,
  });

  final num km;
  final String tempo, pace, kcal, rotuloRitmo;
  final String? motivacao;
  final VoidCallback? onCompartilhar, onAbrirRecordes;
  final List<RecordeAtingido> recordes;

  String get _paceExibido => pace
      .replaceAll("'", ':')
      .replaceAll('"', '')
      .replaceFirst(RegExp(r'\s*/km$'), ' /km');

  @override
  Widget build(BuildContext context) {
    final reduzir = reduzirAnimacoes(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 420),
      child: TweenAnimationBuilder<double>(
        key: ValueKey(reduzir),
        tween: Tween(begin: reduzir ? 1 : 0, end: 1),
        duration: reduzir ? Duration.zero : const Duration(milliseconds: 1860),
        child: _conteudo(context),
        builder: (context, progresso, conteudo) {
          if (progresso == 1) {
            return _painel(
              const CustomPaint(
                size: _tamanhoSelo,
                painter: _SeloConclusao(1, 1, 1),
              ),
              conteudo!,
            );
          }

          final entradaResumo = const Interval(
            .77,
            1,
            curve: Curves.easeInOutCubic,
          ).transform(progresso);
          return Stack(
            children: [
              ExcludeSemantics(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: entradaResumo,
                    child: _painel(
                      SizedBox.fromSize(size: _tamanhoSelo),
                      conteudo!,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Align(
                    alignment: Alignment(0, -entradaResumo),
                    child: Transform.scale(
                      scale: 1.60 - .60 * entradaResumo,
                      child: CustomPaint(
                        size: _tamanhoSelo,
                        painter: _SeloConclusao(
                          const Interval(
                            .02,
                            .37,
                            curve: Curves.easeInOut,
                          ).transform(progresso),
                          const Interval(
                            .16,
                            .57,
                            curve: Curves.easeInOutCubic,
                          ).transform(progresso),
                          const Interval(
                            .42,
                            .66,
                            curve: Curves.easeInOutCubic,
                          ).transform(progresso),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _painel(Widget selo, Widget conteudo) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: const Color(0xFF464646)),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF202020), Color(0xFF181818), Color(0xFF101010)],
        stops: [0, .47, 1],
      ),
    ),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [selo, conteudo]),
    ),
  );

  Widget _conteudo(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const TextoStrider(
        'Treino concluído!',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'PlusJakartaSans',
          color: Color(0xFFF8F8F8),
          fontSize: 28,
          height: 1.18,
          letterSpacing: -.9,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 7),
      TextoStrider(
        motivacao ?? 'Sua conquista está salva.',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Color(0xFFC2C2C2), fontSize: 13),
      ),
      if (recordes.isNotEmpty) ...[
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: onAbrirRecordes,
          icon: const Icon(
            Icons.military_tech_outlined,
            color: Color(0xFFF4CD79),
          ),
          label: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TextoStrider('Novo recorde pessoal'),
              for (final rp in recordes)
                Text(
                  [
                    distanciaRp(rp.marca.metros),
                    tempoRp(rp.marca.ms),
                  ].join(' · '),
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 23),
      LayoutBuilder(
        builder: (context, box) {
          final duasColunas =
              box.maxWidth >= 230 &&
              MediaQuery.textScalerOf(context).scale(12) <= 19;
          final largura = duasColunas ? (box.maxWidth - 8) / 2 : box.maxWidth;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (icone, rotulo, valor) in [
                (
                  Icons.route_outlined,
                  'Distância',
                  "${km.toStringAsFixed(2).replaceAll('.', ',')} km",
                ),
                (Icons.timer_outlined, 'Tempo', tempo),
                (
                  Icons.local_fire_department_outlined,
                  'Calorias',
                  kcal == '—' ? kcal : '$kcal kcal',
                ),
                (Icons.speed_rounded, rotuloRitmo, _paceExibido),
              ])
                SizedBox(
                  width: largura,
                  child: _MetricaConclusao(icone, rotulo, valor),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 13),
      if (onCompartilhar != null) ...[
        TextButton.icon(
          onPressed: onCompartilhar,
          icon: const Icon(
            Icons.ios_share_rounded,
            color: _realceConclusao,
            size: 18,
          ),
          label: const TextoStrider('Compartilhar corrida'),
          style: TextButton.styleFrom(foregroundColor: Colors.white),
        ),
        const SizedBox(height: 4),
      ],
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const TextoStrider('Continuar'),
        ),
      ),
    ],
  );
}

class _MetricaConclusao extends StatelessWidget {
  const _MetricaConclusao(this.icone, this.rotulo, this.valor);

  final IconData icone;
  final String rotulo, valor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
    decoration: BoxDecoration(
      color: const Color(0xFF181818),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icone, color: _realceConclusao, size: 15),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                rotulo,
                style: const TextStyle(color: Color(0xFFC8C8C8), fontSize: 11),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            valor,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              color: Color(0xFFF8F8F8),
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );
}

class _SeloConclusao extends CustomPainter {
  const _SeloConclusao(this.contorno, this.entrada, this.check);

  final double contorno, entrada, check;

  List<Offset> _vertices(Offset centro, double raio) => List.generate(6, (i) {
    final angulo = -math.pi / 2 + i * math.pi / 3;
    return centro + Offset(math.cos(angulo), math.sin(angulo)) * raio;
  });

  Path _hexagono(Offset centro, double raio) =>
      Path()..addPolygon(_vertices(centro, raio), true);

  @override
  void paint(Canvas canvas, Size size) {
    if (contorno == 0) return;
    final centro = size.center(Offset.zero);
    final reflexo = math.sin(math.pi * check);
    final escala = .8 + .2 * contorno + .10 * math.sin(math.pi * contorno);
    canvas.save();
    canvas.translate(centro.dx, centro.dy);
    canvas.scale(escala);
    canvas.translate(-centro.dx, -centro.dy);

    const claro = Color(0xFF9AFCC7);
    const medio = Color(0xFF12834C);
    const escuro = Color(0xFF06351F);
    final halo = Rect.fromCircle(center: centro, radius: 75);
    canvas.drawCircle(
      centro,
      75,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _realceConclusao.withValues(alpha: .2 * entrada + .16 * reflexo),
            _realceConclusao.withValues(alpha: .04 * entrada + .08 * reflexo),
            Colors.transparent,
          ],
          stops: const [.2, .76, 1],
        ).createShader(halo),
    );
    final orbita = Rect.fromCircle(center: centro, radius: 60);
    final arco = _traco(1)
      ..color = _realceConclusao.withValues(alpha: .28 * contorno);
    canvas.drawArc(orbita, -.82, 1.44 * contorno, false, arco);
    canvas.drawArc(orbita, 2.28, 1.5 * contorno, false, arco);

    final separacao = 1 - entrada;
    final inclinacao = contorno * separacao;
    final base = centro + Offset(-7 * separacao, 7 + 15 * separacao);
    final aro = centro + Offset(5 * separacao, -5 * separacao);
    final face = centro + Offset(12 * separacao, -16 * separacao);

    canvas.save();
    canvas.translate(centro.dx, centro.dy);
    canvas.transform(
      (Matrix4.identity()
            ..setEntry(3, 2, .003)
            ..rotateX(.95 * inclinacao)
            ..rotateY(-1.15 * inclinacao))
          .storage,
    );
    canvas.translate(-centro.dx, -centro.dy);

    final entradaBase = Curves.easeOut.transform(contorno);
    canvas.drawPath(
      _hexagono(base, 46),
      Paint()..color = escuro.withValues(alpha: entradaBase),
    );
    if (separacao > 0) {
      final verticesBase = _vertices(base, 46);
      final verticesAro = _vertices(aro, 47);
      for (var i = 0; i < verticesBase.length; i++) {
        final proximo = (i + 1) % verticesBase.length;
        final lado = Path()
          ..addPolygon([
            verticesBase[i],
            verticesBase[proximo],
            verticesAro[proximo],
            verticesAro[i],
          ], true);
        final tom = Color.lerp(escuro, medio, i < 3 ? .47 : .2)!;
        canvas.drawPath(
          lado,
          Paint()..color = tom.withValues(alpha: entrada * separacao),
        );
      }
    }
    final borda = Rect.fromCircle(center: aro, radius: 47);
    final hexagono = _hexagono(aro, 47);
    canvas.drawPath(
      hexagono,
      Paint()
        ..color = Colors.white.withValues(alpha: entrada)
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [claro, _realceConclusao, medio, claro],
          stops: [0, .28, .75, 1],
        ).createShader(borda),
    );
    canvas.drawPath(
      _hexagono(face, 42.5),
      Paint()
        ..color = Colors.white.withValues(alpha: entrada)
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [medio, escuro, Color(0xFF071E14)],
          stops: [0, .69, 1],
        ).createShader(Rect.fromCircle(center: face, radius: 47)),
    );
    canvas.drawPath(
      _hexagono(face, 38),
      _traco(1)..color = claro.withValues(alpha: .2 * entrada),
    );
    if (entrada < 1) {
      final linha = hexagono.computeMetrics().single;
      canvas.drawPath(
        linha.extractPath(0, linha.length * contorno),
        _traco(2.8)..color = claro.withValues(alpha: 1 - entrada),
      );
    }

    if (check > 0) {
      final perimetro = hexagono.computeMetrics().single;
      final inicioReflexo = perimetro.length * .78 * check;
      canvas.drawPath(
        perimetro.extractPath(inicioReflexo, inicioReflexo + 24),
        _traco(2)..color = claro.withValues(alpha: .72 * reflexo),
      );
      final caminho = Path()
        ..moveTo(face.dx - 17, face.dy + 1)
        ..lineTo(face.dx - 5.2, face.dy + 12)
        ..lineTo(face.dx + 18, face.dy - 13);
      final medida = caminho.computeMetrics().single;
      final visivel = medida.extractPath(0, medida.length * check);
      canvas.drawPath(
        visivel.shift(const Offset(0, 2.3)),
        _traco(8)..color = const Color(0x7A000000),
      );
      canvas.drawPath(
        visivel,
        _traco(6.8)
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, _realceConclusao],
          ).createShader(Rect.fromCenter(center: face, width: 45, height: 38)),
      );
    }
    canvas.restore();

    if (check > 0) {
      final brilho = _traco(1.15)
        ..color = _realceConclusao.withValues(alpha: .85 * check);
      for (final (offset, raio) in const [
        (Offset(-59, -28), 2.0),
        (Offset(52, -36), 3.1),
        (Offset(64, 17), 1.5),
        (Offset(-48, 46), 1.4),
        (Offset(37, 55), 1.8),
      ]) {
        final ponto = centro + offset * (.84 + .16 * check + .18 * reflexo);
        final tamanho = raio * (1.6 * check + 1.2 * reflexo);
        canvas.drawLine(
          ponto - Offset(tamanho, 0),
          ponto + Offset(tamanho, 0),
          brilho,
        );
        canvas.drawLine(
          ponto - Offset(0, tamanho),
          ponto + Offset(0, tamanho),
          brilho,
        );
      }
    }
    canvas.restore();
  }

  Paint _traco(double largura) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = largura
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  @override
  bool shouldRepaint(_SeloConclusao antigo) =>
      antigo.contorno != contorno ||
      antigo.entrada != entrada ||
      antigo.check != check;
}
