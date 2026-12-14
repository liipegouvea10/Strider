import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/texto_strider.dart';
import '../telas/telas_social.dart' show paceTexto, tempoAtivo;
import '../ui/strider_ui.dart';
import 'agenda_planilha.dart';
import 'ajuste_planilha.dart' show fasePlanilha, inicioSemanaPlanilha;
import 'componentes_planilha.dart';
import 'modelo_planilha.dart';

enum PeriodoEvolucao {
  semana('Semana'),
  mes('Mês'),
  ciclo('Desde o início');

  const PeriodoEvolucao(this.rotulo);
  final String rotulo;

  bool inclui(DateTime data, DateTime referencia) => switch (this) {
    semana => diasDaSemana(referencia).contains(diaPlanilha(data)),
    mes => data.month == referencia.month && data.year == referencia.year,
    ciclo => true,
  };
}

Color corProgressoPlanilha(int percentual) => switch (percentual) {
  >= 80 => StriderUI.activeText,
  >= 70 => const Color(0xFF72D49E),
  >= 40 => const Color(0xFFF0AA58),
  _ => const Color(0xFFE66D72),
};

class TelaEvolucaoPlanilha extends StatefulWidget {
  const TelaEvolucaoPlanilha({
    super.key,
    required this.plano,
    required this.dataInicial,
    required this.abrir,
  });
  final PlanoTreino plano;
  final DateTime dataInicial;
  final AbrirTreinoAgenda abrir;

  @override
  State<TelaEvolucaoPlanilha> createState() => _TelaEvolucaoPlanilhaState();
}

class _TelaEvolucaoPlanilhaState extends State<TelaEvolucaoPlanilha> {
  PeriodoEvolucao _periodo = PeriodoEvolucao.semana;
  late DateTime _data = diaPlanilha(widget.dataInicial);
  String? _tipo;

  void _mover(int passo) => setState(() {
    _data = _periodo == PeriodoEvolucao.mes
        ? DateTime(_data.year, _data.month + passo)
        : DateTime(_data.year, _data.month, _data.day + passo * 7);
  });

  Future<void> _abrir(TreinoPlanilha treino) async {
    await widget.abrir(treino);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final hoje = diaPlanilha(DateTime.now());
    final treinos =
        widget.plano.treinos
            .where((t) => _periodo.inclui(t.data, _data))
            .toList()
          ..sort((a, b) => a.data.compareTo(b.data));
    final realizados = treinos.where((t) => t.iniciado).toList();
    final previstos = treinos
        .where((t) => !diaPlanilha(t.data).isAfter(hoje))
        .toList();
    final concluidos = previstos.where((t) => t.concluido).length;
    final proporcao = previstos.isEmpty ? 0.0 : concluidos / previstos.length;
    final percentual = (proporcao * 100).round();
    final cor = previstos.isEmpty
        ? const Color(0xFFC0C0C0)
        : corProgressoPlanilha(percentual);
    final km = realizados.fold(0.0, (total, t) => total + (t.km ?? 0));
    final segundos = realizados.fold(
      0,
      (total, t) => total + (t.segundos ?? 0),
    );
    final comRitmo = realizados
        .where((t) => (t.km ?? 0) > 0 && (t.segundos ?? 0) > 0)
        .toList();
    final kmComRitmo = comRitmo.fold(0.0, (total, t) => total + t.km!);
    final tempoComRitmo = comRitmo.fold(0, (total, t) => total + t.segundos!);
    final tipos = comRitmo.map((t) => t.tipo).toSet();
    final tipo = tipos.contains(_tipo)
        ? _tipo
        : tipos.contains('Corrida leve')
        ? 'Corrida leve'
        : tipos.firstOrNull;
    final todosPontos = comRitmo.where((t) => t.tipo == tipo).toList();
    final pontos = todosPontos.reversed.take(12).toList().reversed.toList();
    final locale = IdiomaInterface.de(context).toString();
    final primeiraSessao = widget.plano.treinos.firstOrNull;
    final semana = primeiraSessao == null
        ? null
        : primeiraSessao.semana +
              diasDaSemana(_data).first
                      .difference(inicioSemanaPlanilha(primeiraSessao.data))
                      .inDays ~/
                  7;
    final fase =
        _periodo == PeriodoEvolucao.semana &&
            semana != null &&
            semana >= 1 &&
            semana <= widget.plano.objetivo.semanas
        ? fasePlanilha(widget.plano, semana)
        : null;

    return Scaffold(
      appBar: AppBar(title: const TextoStrider('Evolução')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          SeletorPeriodoPlanilha<PeriodoEvolucao>(
            opcoes: {
              for (final periodo in PeriodoEvolucao.values)
                periodo: periodo.rotulo,
            },
            selecionado: _periodo,
            aoSelecionar: (periodo) => setState(() => _periodo = periodo),
          ),
          if (_periodo != PeriodoEvolucao.ciclo)
            Row(
              children: [
                IconButton(
                  tooltip: mensagemStrider(context, 'Período anterior'),
                  onPressed: () => _mover(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    _periodo == PeriodoEvolucao.mes
                        ? DateFormat.yMMMM(locale).format(_data)
                        : faixaDaSemana(context, _data),
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  tooltip: mensagemStrider(context, 'Próximo período'),
                  onPressed: () => _mover(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          const SizedBox(height: 12),
          PremiumCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.event_available_rounded, color: cor, size: 28),
                      const SizedBox(height: 6),
                      const TextoStrider('Treinos concluídos'),
                      Text(
                        mensagemStrider(context, '{done} de {total}', {
                          'done': concluidos,
                          'total': previstos.length,
                        }),
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox.square(
                  dimension: 84,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: proporcao,
                        color: cor,
                        backgroundColor: cor.withValues(alpha: .16),
                        strokeWidth: 7,
                        strokeCap: StrokeCap.round,
                        semanticsLabel: mensagemStrider(
                          context,
                          'Treinos concluídos',
                        ),
                      ),
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              previstos.isEmpty ? '—' : '$percentual%',
                              style: StriderUI.number.copyWith(fontSize: 28),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (previstos.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: TextoStrider(
                'Nenhum treino previsto até hoje neste período.',
              ),
            ),
          if (fase != null ||
              widget.plano.dataAlvo != null ||
              widget.plano.metaKm != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  if (fase != null) TextoStrider(fase),
                  if (widget.plano.dataAlvo case final data?)
                    Text(
                      mensagemStrider(context, 'Data-alvo · {date}', {
                        'date': dataPlanilha(data, context),
                      }),
                    ),
                  if (widget.plano.metaKm case final km?)
                    Text(
                      mensagemStrider(context, 'Meta · {km} no ciclo', {
                        'km': kmPlanilha(km, context),
                      }),
                    ),
                ],
              ),
            ),
          if (_periodo == PeriodoEvolucao.semana) ...[
            const SizedBox(height: 8),
            GradeAgendaPlanilha(
              plano: widget.plano,
              dias: diasDaSemana(_data),
              selecionado: null,
              agora: hoje,
              aoSelecionar: (dia) async {
                final diarios = treinosDoDia(
                  widget.plano,
                  dia,
                ).where((t) => t.iniciado).toList();
                if (diarios.isNotEmpty) await _abrir(diarios.first);
              },
            ),
          ],
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) {
              final ladoALado =
                  box.maxWidth >= 305 &&
                  MediaQuery.textScalerOf(context).scale(16) <= 20;
              final cards = [
                for (final (icone, titulo, valor) in [
                  (Icons.route_outlined, 'Distância', kmPlanilha(km, context)),
                  (
                    Icons.timer_outlined,
                    'Tempo em movimento',
                    tempoAtivo(segundos),
                  ),
                  (
                    Icons.speed_outlined,
                    'Ritmo médio',
                    kmComRitmo > 0
                        ? paceTexto(tempoComRitmo / kmComRitmo)
                        : '—',
                  ),
                ])
                  PremiumCard(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(icone, color: const Color(0xFFC8C8C8)),
                            const SizedBox(height: 6),
                            TextoStrider(
                              titulo,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          valor,
                          style: StriderUI.number.copyWith(fontSize: 23),
                        ),
                      ],
                    ),
                  ),
              ];
              if (!ladoALado) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: cards,
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [for (final card in cards) Expanded(child: card)],
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          PremiumCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const TextoStrider('Ritmo por treino'),
                if (tipo != null) ...[
                  DropdownButton<String>(
                    value: tipo,
                    isExpanded: true,
                    items: [
                      for (final nome in tipos)
                        DropdownMenuItem(
                          value: nome,
                          child: TextoStrider(nome),
                        ),
                    ],
                    onChanged: (nome) => setState(() => _tipo = nome),
                  ),
                  _GraficoRitmo(
                    key: ValueKey((tipo, _periodo, _data)),
                    treinos: pontos,
                  ),
                ] else
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: TextoStrider(
                      'Ainda não há treinos com ritmo neste período.',
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: realizados.isEmpty
                ? null
                : () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        appBar: AppBar(
                          title: const TextoStrider('Treinos realizados'),
                        ),
                        body: ListView(
                          padding: const EdgeInsets.all(18),
                          children: [
                            for (final treino in realizados.reversed)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: PremiumCard(
                                  padding: EdgeInsets.zero,
                                  child: ListTile(
                                    leading: const Icon(
                                      Icons.directions_run_rounded,
                                    ),
                                    title: TextoStrider(treino.tipo),
                                    subtitle: Text(
                                      [
                                        dataPlanilha(treino.data, context),
                                        if (treino.km case final valor?)
                                          kmPlanilha(valor, context),
                                        if (treino.segundos case final valor?)
                                          tempoAtivo(valor),
                                      ].join(' · '),
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => _abrir(treino),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
            child: const TextoStrider('Ver treinos realizados'),
          ),
        ],
      ),
    );
  }
}

class _GraficoRitmo extends StatefulWidget {
  const _GraficoRitmo({super.key, required this.treinos});
  final List<TreinoPlanilha> treinos;

  @override
  State<_GraficoRitmo> createState() => _GraficoRitmoState();
}

class _GraficoRitmoState extends State<_GraficoRitmo> {
  int? _indice;

  @override
  Widget build(BuildContext context) {
    final treinos = widget.treinos;
    final indice = (_indice ?? treinos.length - 1).clamp(0, treinos.length - 1);
    final treino = treinos[indice];
    final ritmos = [for (final t in treinos) t.segundos! / t.km!];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: mensagemStrider(context, 'Treino anterior'),
              onPressed: indice > 0
                  ? () => setState(() => _indice = indice - 1)
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  '${dataPlanilha(treino.data, context)} · ${paceTexto(ritmos[indice])}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ),
            IconButton(
              tooltip: mensagemStrider(context, 'Próximo treino'),
              onPressed: indice + 1 < treinos.length
                  ? () => setState(() => _indice = indice + 1)
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, box) {
            void selecionar(Offset toque) {
              final faixa = (box.maxWidth - 24).clamp(1.0, double.infinity);
              final novo = (((toque.dx - 12) / faixa) * (treinos.length - 1))
                  .round()
                  .clamp(0, treinos.length - 1);
              if (novo != indice) setState(() => _indice = novo);
            }

            return GestureDetector(
              key: const ValueKey('grafico-ritmo-planilha'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (e) => selecionar(e.localPosition),
              onHorizontalDragStart: (e) => selecionar(e.localPosition),
              onHorizontalDragUpdate: (e) => selecionar(e.localPosition),
              child: CustomPaint(
                size: Size(box.maxWidth, 112),
                painter: _LinhaRitmo(ritmos: ritmos, selecionado: indice),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _LinhaRitmo extends CustomPainter {
  const _LinhaRitmo({required this.ritmos, required this.selecionado});
  final List<double> ritmos;
  final int selecionado;

  @override
  void paint(Canvas canvas, Size size) {
    final ordenados = List<double>.of(ritmos)..sort();
    final min = ordenados.first, max = ordenados.last;
    final faixa = (max - min).clamp(20.0, double.infinity);
    final pontos = [
      for (final (i, ritmo) in ritmos.indexed)
        Offset(
          ritmos.length == 1
              ? size.width / 2
              : 12 + (size.width - 24) * i / (ritmos.length - 1),
          size.height / 2 +
              (ritmo - (min + max) / 2) / faixa * (size.height - 24),
        ),
    ];
    final linha = Path()..moveTo(pontos.first.dx, pontos.first.dy);
    for (final ponto in pontos.skip(1)) {
      linha.lineTo(ponto.dx, ponto.dy);
    }
    final ativo = pontos[selecionado];
    const realce = StriderUI.activeText;
    canvas.drawLine(
      Offset(ativo.dx, 0),
      Offset(ativo.dx, size.height),
      Paint()..color = realce.withValues(alpha: .28),
    );
    canvas.drawPath(
      linha,
      Paint()
        ..color = realce
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(
      ativo,
      10,
      Paint()..color = realce.withValues(alpha: .20),
    );
    for (final ponto in pontos) {
      canvas.drawCircle(
        ponto,
        ponto == ativo ? 5 : 3.5,
        Paint()..color = realce,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LinhaRitmo oldDelegate) =>
      oldDelegate.selecionado != selecionado || oldDelegate.ritmos != ritmos;
}
