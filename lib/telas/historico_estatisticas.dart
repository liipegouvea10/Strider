import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../servico_armazenamento.dart';
import '../ui/atividade_deslizavel.dart';
import '../ui/strider_ui.dart';
import '../ui/card_corrida.dart';
import 'detalhes_corrida.dart';

List<Map<String, dynamic>> filtrarHistorico(
  List<Map<String, dynamic>> corridas,
  String periodo,
  DateTime agora, {
  bool incluirPedal = false,
}) {
  final hoje = DateTime(agora.year, agora.month, agora.day);
  final inicio = switch (periodo) {
    'Diário' => hoje,
    'Semanal' => hoje.subtract(Duration(days: hoje.weekday - 1)),
    'Mensal' => DateTime(agora.year, agora.month),
    _ => null,
  };
  final fim = switch (periodo) {
    'Diário' => hoje.add(const Duration(days: 1)),
    'Semanal' =>
      hoje
          .subtract(Duration(days: hoje.weekday - 1))
          .add(const Duration(days: 7)),
    'Mensal' => DateTime(agora.year, agora.month + 1),
    _ => null,
  };
  return corridas.where((r) {
    if (!incluirPedal &&
        (r['atividade'] as Map?)?['activity_type'] == 'cycle') {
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
    final km = lista.fold<double>(
      0,
      (s, r) => s + (r['distanciaKm'] as num).toDouble(),
    );
    final seconds = lista.fold<int>(
      0,
      (s, r) => s + (r['segundosTotais'] as num).toInt(),
    );
    return Scaffold(
      appBar: AppBar(
        title: TextoStrider(
          widget.minhasAtividades
              ? 'Minhas atividades'
              : 'Histórico e estatísticas',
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
          PremiumCard(
            child: Wrap(
              spacing: 24,
              runSpacing: 16,
              children: [
                Metrica(
                  '${km.toStringAsFixed(2)} km',
                  'Distância',
                  estiloValor: StriderUI.metricaCorrida,
                ),
                Metrica(
                  '${lista.length}',
                  widget.minhasAtividades ? 'Atividades' : 'Corridas',
                  estiloValor: StriderUI.metricaCorrida,
                ),
                Metrica(
                  '${paceFeed(km, seconds)} /km',
                  'Ritmo médio',
                  estiloValor: StriderUI.metricaCorrida,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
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
                    title: Text(
                      (r['atividade'] as Map?)?['title'] ?? 'Corrida',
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
                                    '${(r['distanciaKm'] as num).toStringAsFixed(2)} km • ${tempoFeed(r['segundosTotais'])} • ${paceFeed(r['distanciaKm'], r['segundosTotais'])} /km',
                                style: StriderUI.metricaCorrida.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (widget.minhasAtividades && r['_sync'] == 'pendente')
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
                          onPublicar:
                              widget.onPublicar == null ||
                                  (r['atividade'] as Map?)?['activity_type'] ==
                                      'cycle'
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
