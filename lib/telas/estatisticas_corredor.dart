import 'package:strider/modelos/modalidade_atividade.dart';

import 'package:flutter/material.dart';
import '../l10n/texto_strider.dart';
import '../servico_feed.dart';
import '../ui/card_corrida.dart';
import '../ui/strider_ui.dart';
import '../ui/cores_strider.dart';
import '../ui/resumo_estatisticas_corrida.dart';
import 'detalhes_corrida.dart';

List<Map<String, dynamic>> atividadesDoPeriodo(
  List<Map<String, dynamic>> atividades,
  String periodo,
  DateTime agora, {
  DateTimeRange? intervalo,
}) {
  final hoje = DateTime(agora.year, agora.month, agora.day);
  final inicio = periodo == 'Personalizado' && intervalo != null
      ? DateUtils.dateOnly(intervalo.start)
      : periodo == 'Diário'
      ? hoje
      : periodo == 'Semanal'
      ? hoje.subtract(Duration(days: hoje.weekday - 1))
      : DateTime(agora.year, agora.month);
  final fim = periodo == 'Personalizado' && intervalo != null
      ? DateTime(intervalo.end.year, intervalo.end.month, intervalo.end.day + 1)
      : periodo == 'Diário'
      ? DateTime(hoje.year, hoje.month, hoje.day + 1)
      : periodo == 'Semanal'
      ? inicio.add(const Duration(days: 7))
      : DateTime(agora.year, agora.month + 1);
  return atividades.where((a) {
    if (!ModalidadeAtividade.doRegistro(a).pontuaCorrida) return false;
    if (a['km'] is! num || a['seconds'] is! num) return false;
    if (!(a['km'] as num).isFinite ||
        !(a['seconds'] as num).isFinite ||
        (a['km'] as num) < 0 ||
        (a['seconds'] as num) < 0) {
      return false;
    }
    final data = DateTime.tryParse('${a['created_at']}')?.toLocal();
    if (periodo == 'Total' || periodo == 'Todo o histórico') {
      return data != null;
    }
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
  DateTimeRange? intervalo;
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
      intervalo: intervalo,
    );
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
            FiltrosEstatisticasCorrida(
              periodo: periodo,
              intervalo: intervalo,
              aoSelecionar: (p) => setState(() => periodo = p),
              aoEscolherIntervalo: (r) => setState(() {
                intervalo = r;
                periodo = 'Personalizado';
              }),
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
              ResumoEstatisticasCorrida(atividades: lista),
              const SizedBox(height: 16),
              const TextoStrider(
                'Resumo das atividades públicas por data de publicação.',
                style: TextStyle(color: Colors.white60, fontSize: 12),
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
