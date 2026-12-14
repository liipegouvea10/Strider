import 'package:strider/l10n/texto_strider.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../ui/conquistas_periodo.dart';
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
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now(),
        inicio = inicioPeriodoCorridas(DateTime.now(), mes);
    final fim = mes
        ? DateTime(now.year, now.month + 1)
        : inicio.add(const Duration(days: 7));
    final corridas = filtrarCorridasPeriodo(widget.corridas, inicio, fim);
    final km = corridas.fold<double>(
      0,
      (s, r) => s + ((r['distanciaKm'] as num?) ?? 0).toDouble(),
    );
    final tempo = corridas.fold<int>(
      0,
      (s, r) => s + ((r['segundosTotais'] as num?) ?? 0).toInt(),
    );
    final dias = List<double>.filled(
      mes ? DateTime(now.year, now.month + 1, 0).day : 7,
      0,
    );
    double elev = 0, kcal = 0;
    int comKcal = 0;
    bool temElev = false;
    for (final r in corridas) {
      final date = DateTime.parse(r['data']).toLocal();
      dias[mes ? date.day - 1 : date.weekday - 1] +=
          ((r['distanciaKm'] as num?) ?? 0).toDouble();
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
    final maior = dias.fold<double>(1, math.max);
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
    Widget bars() => Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(
        dias.length,
        (i) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  dias[i].toStringAsFixed(1),
                  style: const TextStyle(fontSize: 10),
                ),
                const SizedBox(height: 6),
                Container(
                  height: dias[i] == 0 ? 2 : math.max(4, 115 * dias[i] / maior),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    gradient: const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Color(0xFF11874C),
                        StriderUI.activeText,
                        Color(0xFF109858),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: StriderUI.activeText.withValues(alpha: .16),
                        blurRadius: 8,
                        offset: const Offset(2, 3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  mes
                      ? '${i + 1}'
                      : ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'][i],
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(mes ? 'Seu mês' : 'Sua semana')),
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
                      onTap: () => setState(() => mes = item.$1),
                      child: Text(item.$2, textAlign: TextAlign.center),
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
                              Icon(s.$3, color: StriderUI.primary, size: 22),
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
                    estiloValor: StriderUI.metricaCorrida,
                  ),
                ),
                Expanded(
                  child: Metrica(
                    '${corridas.length}',
                    'Total de Corridas',
                    estiloValor: StriderUI.metricaCorrida,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PremiumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mes ? 'Evolução do mês' : 'Evolução da semana',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 175,
                  child: mes
                      ? SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(
                            width: dias.length * 36.0,
                            child: bars(),
                          ),
                        )
                      : bars(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          TextoStrider(
            'Corridas realizadas',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (corridas.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: TextoStrider('Nenhuma corrida neste período.'),
            ),
          for (final r in corridas)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: PremiumCard(
                padding: const EdgeInsets.all(12),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.route, color: StriderUI.primary),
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
