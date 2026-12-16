import 'package:flutter/material.dart';
import '../l10n/texto_strider.dart';
import '../servico_feed.dart';
import '../ui/card_corrida.dart';
import '../ui/strider_ui.dart';
import '../ui/cores_strider.dart';
import 'detalhes_corrida.dart';

List<Map<String, dynamic>> atividadesDoPeriodo(
  List<Map<String, dynamic>> atividades,
  String periodo,
  DateTime agora,
) {
  final hoje = DateTime(agora.year, agora.month, agora.day);
  final inicio = periodo == 'Semanal'
      ? hoje.subtract(Duration(days: hoje.weekday - 1))
      : DateTime(agora.year, agora.month);
  final fim = periodo == 'Semanal'
      ? inicio.add(const Duration(days: 7))
      : DateTime(agora.year, agora.month + 1);
  return atividades.where((a) {
    if (a['activity_type'] == 'cycle') return false;
    if (a['km'] is! num || a['seconds'] is! num) return false;
    if (!(a['km'] as num).isFinite ||
        !(a['seconds'] as num).isFinite ||
        (a['km'] as num) < 0 ||
        (a['seconds'] as num) < 0) {
      return false;
    }
    final data = DateTime.tryParse('${a['created_at']}')?.toLocal();
    if (periodo == 'Total') return data != null;
    return data != null && !data.isBefore(inicio) && data.isBefore(fim);
  }).toList();
}

class EstatisticasCorredor extends StatefulWidget {
  const EstatisticasCorredor({
    super.key,
    required this.id,
    required this.service,
    this.nome,
  });
  final String id;
  final String? nome;
  final ServicoFeed service;
  @override
  State<EstatisticasCorredor> createState() => _EstatisticasCorredorState();
}

class _EstatisticasCorredorState extends State<EstatisticasCorredor> {
  List<Map<String, dynamic>>? atividades;
  String periodo = 'Semanal';
  bool erro = false;
  int versao = 0;
  @override
  void initState() {
    super.initState();
    carregar();
  }

  Future<void> carregar() async {
    final atual = ++versao;
    setState(() {
      erro = false;
      atividades = null;
    });
    try {
      final itens = <String, Map<String, dynamic>>{};
      var offset = 0;
      while (true) {
        final pagina = await widget.service.pagina('strider_public_runs', {
          'p_user': widget.id,
          'p_offset': offset,
        });
        if (!mounted || atual != versao) return;
        final lote = itensFeed(pagina);
        for (final a in lote) {
          itens['${a['id']}'] = a;
        }
        offset += lote.length;
        final total = (pagina['count'] as num?)?.toInt() ?? offset;
        if (lote.isEmpty || offset >= total) break;
      }
      if (mounted && atual == versao) {
        setState(() => atividades = itens.values.toList());
      }
    } catch (_) {
      if (mounted && atual == versao) setState(() => erro = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lista = atividadesDoPeriodo(
      atividades ?? [],
      periodo,
      DateTime.now(),
    );
    final km = lista.fold<double>(0, (s, a) => s + (a['km'] as num).toDouble());
    final segundos = lista.fold<num>(0, (s, a) => s + (a['seconds'] as num));
    final calorias = lista
        .where(
          (a) =>
              a['kcal'] is num &&
              (a['kcal'] as num).isFinite &&
              (a['kcal'] as num) >= 0,
        )
        .toList();
    final kcal = calorias.fold<num>(0, (s, a) => s + (a['kcal'] as num));
    final metricas = <(IconData, String, String)>[
      (Icons.directions_run_rounded, 'Corridas', '${lista.length}'),
      (Icons.route_outlined, 'Distância', '${km.toStringAsFixed(2)} km'),
      (
        Icons.speed_outlined,
        'Ritmo médio',
        km > 0 && segundos > 0 ? '${paceFeed(km, segundos)} /km' : '—',
      ),
      (Icons.timer_outlined, 'Tempo acumulado', tempoFeed(segundos)),
      (
        Icons.local_fire_department_outlined,
        'Calorias',
        calorias.isEmpty ? '—' : '${kcal.round()} kcal',
      ),
      (
        Icons.straighten_outlined,
        'Distância média',
        lista.isEmpty ? '—' : '${(km / lista.length).toStringAsFixed(2)} km',
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const TextoStrider('Estatísticas do corredor')),
      body: RefreshIndicator(
        onRefresh: carregar,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            if (widget.nome != null)
              Text(widget.nome!, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in ['Semanal', 'Mensal', 'Total'])
                  ChoiceChip(
                    label: TextoStrider(p),
                    selected: periodo == p,
                    onSelected: (_) => setState(() => periodo = p),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            if (erro)
              TextButton(
                onPressed: carregar,
                child: const TextoStrider(
                  'Não foi possível carregar as estatísticas. Tentar novamente',
                ),
              )
            else if (atividades == null)
              const Center(child: CircularProgressIndicator())
            else ...[
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns =
                      constraints.maxWidth < 300 ||
                          MediaQuery.textScalerOf(context).scale(14) > 20
                      ? 1
                      : 2;
                  final width =
                      (constraints.maxWidth - (columns - 1) * 12) / columns;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final m in metricas)
                        SizedBox(
                          width: width,
                          child: PremiumCard(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(m.$1, size: 22, color: verdeStrider),
                                const SizedBox(height: 12),
                                Text(
                                  m.$3,
                                  style: StriderUI.metricaCorrida.copyWith(
                                    fontSize: 24,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextoStrider(
                                  m.$2,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              const TextoStrider(
                'Resumo das atividades públicas por data de publicação.',
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
              if (calorias.length < lista.length)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: TextoStrider(
                    'Calorias: somente valores registrados nas atividades.',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 24),
              TextoStrider(
                'Atividades do período',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              if (lista.isEmpty)
                const TextoStrider('Nenhuma corrida pública neste período.'),
              for (final a in lista)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PremiumCard(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      leading: const Icon(
                        Icons.directions_run_rounded,
                        color: verdeStrider,
                      ),
                      title: Text(
                        '${a['caption'] ?? mensagemStrider(context, 'Corrida')}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${(a['km'] as num).toStringAsFixed(2)} km · ${tempoFeed(a['seconds'] as num)}\n${quandoFeed('${a['created_at']}')}',
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => DetalhesCorrida(a),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
