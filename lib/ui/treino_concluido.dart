part of 'feedback_strider.dart';

const _realceConclusao = verdeStrider;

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
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
    constraints: const BoxConstraints(maxWidth: 420),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF202020), Color(0xFF101010)],
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: _conteudo(context),
      ),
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

/// Entrada da tela de salvamento. O resumo só recebe foco após a celebração.
class CelebracaoConclusaoAtividade extends StatefulWidget {
  const CelebracaoConclusaoAtividade({super.key, required this.resumo});

  final Widget resumo;

  @override
  State<CelebracaoConclusaoAtividade> createState() =>
      _CelebracaoConclusaoAtividadeState();
}

class _CelebracaoConclusaoAtividadeState
    extends State<CelebracaoConclusaoAtividade> {
  bool _concluida = false;

  void _mostrarResumo() {
    if (mounted && !_concluida) setState(() => _concluida = true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduzirAnimacoes(context)) _concluida = true;
  }

  @override
  Widget build(BuildContext context) {
    if (_concluida) return widget.resumo;
    return Scaffold(
      backgroundColor: const Color(0xFF080808),
      body: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1850),
        onEnd: _mostrarResumo,
        builder: (context, progresso, titulo) => Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              child: CustomPaint(painter: _TrajetoConclusao(progresso)),
            ),
            ExcludeSemantics(
              child: Stack(
                children: [
                  Align(
                    alignment: const Alignment(.61, -.65),
                    child: Transform.rotate(
                      angle: -.2,
                      child: Opacity(
                        opacity:
                            const Interval(.18, .49).transform(progresso) * .65,
                        child: const CustomPaint(
                          size: Size(30, 22),
                          painter: _TenisConclusao(),
                        ),
                      ),
                    ),
                  ),
                  for (final (alinhamento, atraso) in const [
                    (Alignment(-.68, -.36), .16),
                    (Alignment(.73, .22), .30),
                    (Alignment(-.34, .68), .48),
                  ])
                    Align(
                      alignment: alinhamento,
                      child: _CurtidaConclusao(
                        entrada: const Interval(
                          .0,
                          .34,
                          curve: Curves.easeOut,
                        ).transform((progresso - atraso).clamp(0.0, 1.0)),
                      ),
                    ),
                ],
              ),
            ),
            SafeArea(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Transform.translate(
                        offset: Offset(0, 16 * (1 - progresso)),
                        child: Opacity(
                          opacity: const Interval(
                            .14,
                            .43,
                          ).transform(progresso),
                          child: titulo,
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: IconButton(
                        onPressed: _mostrarResumo,
                        tooltip: mensagemStrider(context, 'Pular animação'),
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: CustomPaint(
                size: Size(86, 60),
                painter: _TenisConclusao(),
              ),
            ),
            SizedBox(height: 16),
            TextoStrider(
              'Mandou bem!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 42,
                height: 1.1,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurtidaConclusao extends StatelessWidget {
  const _CurtidaConclusao({required this.entrada});

  final double entrada;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: Offset(0, 20 * (1 - entrada)),
    child: Opacity(
      opacity: entrada * .58,
      child: const Icon(Icons.thumb_up_outlined, size: 24, color: Colors.white),
    ),
  );
}

class _TrajetoConclusao extends CustomPainter {
  const _TrajetoConclusao(this.progresso);

  final double progresso;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rota = Path()
      ..moveTo(-w * .12, h * .71)
      ..cubicTo(w * .08, h * .71, w * .12, h * .61, w * .29, h * .59)
      ..cubicTo(w * .65, h * .54, w * .62, h * .31, w * 1.08, h * .24);
    final medida = rota.computeMetrics().first;
    final fim = medida.length * Curves.easeOutCubic.transform(progresso);
    final trecho = medida.extractPath(0, fim);
    final tinta = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      trecho,
      tinta
        ..strokeWidth = 32
        ..color = const Color(0x2422E788)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    canvas.drawPath(
      trecho,
      tinta
        ..strokeWidth = 5
        ..shader = const LinearGradient(
          colors: [Color(0xFF07774B), verdeStrider, Color(0xFFB0FFD6)],
        ).createShader(Offset.zero & size)
        ..maskFilter = null,
    );
  }

  @override
  bool shouldRepaint(_TrajetoConclusao antigo) => progresso != antigo.progresso;
}

class _TenisConclusao extends CustomPainter {
  const _TenisConclusao();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 86, size.height / 60);
    final tinta = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.8;
    final tenis = Path()
      ..moveTo(9, 43)
      ..lineTo(14, 19)
      ..quadraticBezierTo(15, 15, 21, 18)
      ..lineTo(28, 24)
      ..quadraticBezierTo(34, 28, 37, 22)
      ..lineTo(41, 13)
      ..quadraticBezierTo(43, 9, 47, 13)
      ..lineTo(59, 29)
      ..quadraticBezierTo(64, 35, 73, 37)
      ..quadraticBezierTo(81, 39, 81, 46)
      ..quadraticBezierTo(81, 51, 72, 52)
      ..lineTo(18, 52)
      ..quadraticBezierTo(8, 52, 9, 43)
      ..close();
    canvas.drawPath(tenis, tinta);
    canvas.drawLine(const Offset(11, 44), const Offset(80, 44), tinta);
    canvas.drawLine(const Offset(43, 22), const Offset(50, 17), tinta);
    canvas.drawLine(const Offset(48, 28), const Offset(55, 23), tinta);
    canvas.drawLine(const Offset(54, 34), const Offset(61, 29), tinta);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TenisConclusao antigo) => false;
}
