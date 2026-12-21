import 'package:strider/modelos/modalidade_atividade.dart';

import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../servico_armazenamento.dart';
import '../ui/atividade_deslizavel.dart';
import '../ui/strider_ui.dart';
import '../ui/card_corrida.dart';
import 'detalhes_corrida.dart';
import '../ui/resumo_estatisticas_corrida.dart';

List<Map<String, dynamic>> filtrarHistorico(
  List<Map<String, dynamic>> corridas,
  String periodo,
  DateTime agora, {
  bool incluirPedal = false,
  DateTimeRange? intervalo,
}) {
  final hoje = DateTime(agora.year, agora.month, agora.day);
  final inicio = switch (periodo) {
    'Diário' => hoje,
    'Semanal' => hoje.subtract(Duration(days: hoje.weekday - 1)),
    'Mensal' => DateTime(agora.year, agora.month),
    'Personalizado' =>
      intervalo == null ? null : DateUtils.dateOnly(intervalo.start),
    _ => null,
  };
  final fim = switch (periodo) {
    'Diário' => hoje.add(const Duration(days: 1)),
    'Semanal' =>
      hoje
          .subtract(Duration(days: hoje.weekday - 1))
          .add(const Duration(days: 7)),
    'Mensal' => DateTime(agora.year, agora.month + 1),
    'Personalizado' =>
      intervalo == null
          ? null
          : DateTime(
              intervalo.end.year,
              intervalo.end.month,
              intervalo.end.day + 1,
            ),
    _ => null,
  };
  return corridas.where((r) {
    if (!incluirPedal && !ModalidadeAtividade.doRegistro(r).pontuaCorrida) {
      return false;
    }
    final data = DateTime.tryParse(r['data'] ?? '')?.toLocal();
    return data != null &&
        (inicio == null || !data.isBefore(inicio)) &&
        (fim == null || data.isBefore(fim));
  }).toList();
}

String dataHistorico(String raw) {
  final d = DateTime.parse(raw).toLocal();
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

class HistoricoEstatisticas extends StatefulWidget {
  const HistoricoEstatisticas({
    super.key,
    this.minhasAtividades = false,
    this.onPublicar,
  });

  final bool minhasAtividades;
  final ValueChanged<String>? onPublicar;

  @override
  State<HistoricoEstatisticas> createState() => _HistoricoEstatisticasState();
}

class _HistoricoEstatisticasState extends State<HistoricoEstatisticas> {
  List<Map<String, dynamic>>? corridas;
  String periodo = 'Todo o histórico', busca = '';
  DateTimeRange? intervalo;
  String? erro;
  late final conta = ServicoArmazenamento.contaAtual;
  @override
  void initState() {
    super.initState();
    carregar();
  }

  Future<void> carregar() async {
    try {
      final r = await ServicoArmazenamento.carregarCorridas();
      if (mounted && conta == ServicoArmazenamento.contaAtual) {
        setState(() {
          corridas = r;
          erro = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => erro = 'Não foi possível carregar o histórico.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lista =
        filtrarHistorico(
          corridas ?? [],
          periodo,
          DateTime.now(),
          incluirPedal: widget.minhasAtividades,
          intervalo: intervalo,
        ).where((r) {
          if (busca.isEmpty) return true;
          final titulo = (r['atividade'] as Map?)?['title'] ?? 'Corrida';
          return '$titulo ${dataHistorico(r['data'])}'.toLowerCase().contains(
            busca,
          );
        }).toList();
    if (widget.minhasAtividades) {
      lista.sort(
        (a, b) =>
            DateTime.parse(b['data']).compareTo(DateTime.parse(a['data'])),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: TextoStrider(
          widget.minhasAtividades
              ? 'Minhas atividades'
              : 'Estatísticas e evolução',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (widget.minhasAtividades) ...[
            TextField(
              onChanged: (texto) =>
                  setState(() => busca = texto.trim().toLowerCase()),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hint: TextoStrider('Pesquisar atividades'),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (!widget.minhasAtividades)
            FiltrosEstatisticasCorrida(
              periodo: periodo,
              intervalo: intervalo,
              aoSelecionar: (p) => setState(() => periodo = p),
              aoEscolherIntervalo: (r) => setState(() {
                intervalo = r;
                periodo = 'Personalizado';
              }),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in [
                  'Diário',
                  'Semanal',
                  'Mensal',
                  'Todo o histórico',
                ])
                  ChoiceChip(
                    label: TextoStrider(p),
                    selected: periodo == p,
                    onSelected: (_) => setState(() => periodo = p),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          if (!widget.minhasAtividades && corridas != null && erro == null) ...[
            ResumoEstatisticasCorrida(
              atividades: [
                for (final r in lista)
                  {
                    'km': r['distanciaKm'],
                    'seconds': r['segundosTotais'],
                    'kcal': (r['atividade'] as Map?)?['kcal'] ?? r['kcal'],
                  },
              ],
            ),
            const SizedBox(height: 16),
          ],
          if (corridas == null && erro == null) const LinearProgressIndicator(),
          if (erro != null)
            TextButton(
              onPressed: carregar,
              child: Text('$erro Tentar novamente'),
            ),
          if (corridas != null && lista.isEmpty)
            TextoStrider(
              busca.isNotEmpty
                  ? 'Nenhuma atividade encontrada.'
                  : widget.minhasAtividades
                  ? 'Nenhuma atividade neste período.'
                  : 'Nenhuma corrida neste período.',
            ),
          if (widget.minhasAtividades)
            for (final r in lista)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AtividadeDeslizavel(
                  key: ValueKey(r['id']),
                  corrida: r,
                  onExcluir: carregar,
                  child: PremiumCard(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      leading: Icon(
                        ModalidadeAtividade.doRegistro(r).icone,
                        color: StriderUI.emphasis,
                      ),
                      title: Text(
                        (r['atividade'] as Map?)?['title'] ??
                            ModalidadeAtividade.doRegistro(r).nome,
                      ),
                      subtitle: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              text: '${dataHistorico(r['data'])}\n',
                              children: [
                                TextSpan(
                                  text:
                                      '${(r['distanciaKm'] as num).toStringAsFixed(2)} km • ${tempoFeed(r['segundosTotais'])} • ${ModalidadeAtividade.doRegistro(r).ritmoOuVelocidade(r['distanciaKm'] as num, ModalidadeAtividade.segundosEmMovimento(r, r['segundosTotais'] as num))}',
                                  style: StriderUI.metricaCorrida.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (widget.minhasAtividades &&
                              r['_sync'] == 'pendente')
                            const TextoStrider(
                              'Salvo localmente • Aguardando sincronização',
                              style: TextStyle(
                                color: StriderUI.emphasis,
                                fontSize: 10,
                              ),
                            ),
                        ],
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => DetalhesCorrida(
                            r,
                            onPublicar: widget.onPublicar == null
                                ? null
                                : () => widget.onPublicar!(r['id'] as String),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
