import 'package:strider/l10n/texto_strider.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../modelos/modalidade_atividade.dart';
import '../ui/conquistas_periodo.dart';
import '../ui/grafico_evolucao_corridas.dart';
import '../ui/card_corrida.dart';
import '../ui/strider_ui.dart';
import 'detalhes_corrida.dart';

DateTime inicioPeriodoCorridas(DateTime now, bool mes) => mes
    ? DateTime(now.year, now.month)
    : DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: now.weekday - 1));
List<Map<String, dynamic>> filtrarCorridasPeriodo(
  List<Map<String, dynamic>> corridas,
  DateTime inicio,
  DateTime fim,
) =>
    corridas.where((r) {
      if (!ModalidadeAtividade.doRegistro(r).pontuaCorrida) return false;
      final d = DateTime.tryParse('${r['data']}')?.toLocal();
      return d != null && !d.isBefore(inicio) && d.isBefore(fim);
    }).toList()..sort(
      (a, b) => DateTime.parse(
        '${b['data']}',
      ).compareTo(DateTime.parse('${a['data']}')),
    );

class DetalhesSemana extends StatefulWidget {
  const DetalhesSemana({super.key, required this.corridas});
  final List<Map<String, dynamic>> corridas;
  @override
  State<DetalhesSemana> createState() => _DetalhesSemanaState();
}

class _DetalhesSemanaState extends State<DetalhesSemana> {
  bool mes = false;
  var metrica = MetricaEvolucao.distancia;
  int? faixaSelecionada;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final inicio = inicioPeriodoCorridas(now, mes);
    final fim = mes
        ? DateTime(now.year, now.month + 1)
        : DateTime(inicio.year, inicio.month, inicio.day + 7);
    final corridas = filtrarCorridasPeriodo(widget.corridas, inicio, fim);
    final faixas = agruparEvolucao(
      corridas,
      inicio: inicio,
      fim: fim,
      mensal: mes,
    );
    final selecao = faixaSelecionada;
    final corridasExibidas = selecao != null && selecao < faixas.length
        ? faixas[selecao].corridas
        : corridas;
    final km = corridas.fold<double>(
      0,
      (s, r) => s + ((r['distanciaKm'] as num?) ?? 0).toDouble(),
    );
    final tempo = corridas.fold<int>(
      0,
      (s, r) => s + ((r['segundosTotais'] as num?) ?? 0).toInt(),
    );
    double elev = 0, kcal = 0;
    int comKcal = 0;
    bool temElev = false;
    for (final r in corridas) {
      final a = r['atividade'] as Map? ?? r;
      if (a['kcal'] is num) {
        kcal += (a['kcal'] as num).toDouble();
        comKcal++;
      }
      for (final p in (a['splits'] as List? ?? [])) {
        if (p['e'] is num) {
          temElev = true;
          elev += math.max(0, (p['e'] as num).toDouble());
        }
      }
    }
    final stats = [
      ('${km.toStringAsFixed(2)} km', 'Distância', Icons.route),
      (tempoFeed(tempo), 'Tempo em Movimento', Icons.timer_outlined),
      (paceFeed(km, tempo), 'Ritmo Médio /km', Icons.speed),
      (
        corridas.isEmpty
            ? '0 kcal'
            : comKcal == 0
            ? '—'
            : '${kcal.round()} kcal',
        comKcal > 0 && comKcal < corridas.length
            ? 'Calorias · dados parciais'
            : 'Calorias Queimadas',
        Icons.local_fire_department_outlined,
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: TextoStrider(mes ? 'Seu mês' : 'Sua semana')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              for (final item in [(false, 'Semana'), (true, 'Mês')])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: BotaoRelevo(
                      ativo: mes == item.$1,
                      onTap: () {
                        if (mes == item.$1) return;
                        setState(() {
                          mes = item.$1;
                          faixaSelecionada = null;
                        });
                      },
                      child: TextoStrider(item.$2, textAlign: TextAlign.center),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          for (final row in [stats.take(2), stats.skip(2)])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final s in row)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: PremiumCard(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(s.$3, color: StriderUI.activeText, size: 22),
                              const SizedBox(height: 8),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  s.$1,
                                  style: StriderUI.metricaCorrida,
                                ),
                              ),
                              Text(
                                s.$2,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          PremiumCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Metrica(
                    temElev ? '${elev.round()} m' : '—',
                    'Elevação positiva · parciais',
                    icone: Icons.landscape_outlined,
                    estiloValor: StriderUI.metricaCorrida,
                  ),
                ),
                Expanded(
                  child: Metrica(
                    '${corridas.length}',
                    'Total de Corridas',
                    icone: Icons.directions_run_rounded,
                    estiloValor: StriderUI.metricaCorrida,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GraficoEvolucaoCorridas(
            faixas: faixas,
            mensal: mes,
            hoje: now,
            metrica: metrica,
            selecao: selecao != null && selecao < faixas.length
                ? selecao
                : null,
            onMetrica: (valor) => setState(() => metrica = valor),
            onSelecionar: (valor) {
              if (faixaSelecionada != valor) {
                setState(() => faixaSelecionada = valor);
              }
            },
          ),
          const SizedBox(height: 24),
          TextoStrider(
            'Corridas realizadas',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (corridasExibidas.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: TextoStrider('Nenhuma corrida neste período.'),
            ),
          for (final r in corridasExibidas)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: PremiumCard(
                padding: const EdgeInsets.all(12),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.route, color: StriderUI.activeText),
                  title: Text((r['atividade'] as Map?)?['title'] ?? 'Corrida'),
                  subtitle: Text(
                    '${(r['distanciaKm'] as num).toStringAsFixed(2)} km • ${tempoFeed(r['segundosTotais'])} • ${paceFeed(r['distanciaKm'], r['segundosTotais'])}/km',
                    style: StriderUI.metricaCorrida.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => DetalhesCorrida(r)),
                  ),
                ),
              ),
            ),
          ConquistasDoPeriodo(
            key: ValueKey(inicio),
            inicio: inicio,
            fim: fim,
            titulo: mes
                ? 'Troféus conquistados no mês'
                : 'Troféus Conquistados na Semana',
          ),
        ],
      ),
    );
  }
}
