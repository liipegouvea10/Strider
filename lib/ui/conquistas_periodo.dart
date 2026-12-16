import 'package:strider/l10n/texto_strider.dart';
import '../modelos/modelo_trofeu.dart';
import 'package:flutter/material.dart';
import '../servico_competicao.dart';
import '../servico_armazenamento.dart';
import 'strider_ui.dart';
import 'trofeu_premium.dart';
import 'moldura_premium.dart';
import 'feedback_strider.dart';

class DestaquesConquistas extends StatelessWidget {
  const DestaquesConquistas({super.key, required this.items});
  final List<Map<String, dynamic>> items;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final item in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: SurgirStrider(
            child: PremiumCard(
              accent: StriderUI.emphasis,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  if (item['frame'] is String)
                    MolduraPremium(
                      id: item['frame'],
                      radius: 27,
                      child: const Icon(Icons.directions_run, size: 22),
                    )
                  else
                    const TrofeuPremium(unlocked: true, size: 54),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['frame'] is String
                              ? 'Nova moldura conquistada!'
                              : 'Troféu conquistado!',
                          style: const TextStyle(
                            fontSize: 11,
                            color: StriderUI.emphasis,
                          ),
                        ),
                        Text(
                          item['title'] as String? ?? 'Conquista',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (item['unlocked_at'] is String)
                          Text(
                            dataConquista(item['unlocked_at']),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

String dataConquista(String raw) {
  final d = DateTime.tryParse(raw)?.toLocal();
  return d == null
      ? ''
      : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

class ConquistasDoPeriodo extends StatefulWidget {
  const ConquistasDoPeriodo({
    super.key,
    required this.inicio,
    required this.fim,
    this.service,
    this.titulo = "Troféus Conquistados na Semana",
  });
  final DateTime inicio, fim;
  final String titulo;
  final ServicoCompeticao? service;
  @override
  State<ConquistasDoPeriodo> createState() => _ConquistasDoPeriodoState();
}

class _ConquistasDoPeriodoState extends State<ConquistasDoPeriodo> {
  List<Map<String, dynamic>>? items;
  String? erro;
  late final conta = ServicoArmazenamento.contaAtual;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (conta == 'visitante') {
      setState(() => items = []);
      return;
    }
    try {
      final service = widget.service ?? ServicoCompeticao();
      final pages = await Future.wait([
        service.ler('strider_achievements'),
        service.ler('strider_rpg_trophies'),
      ]);
      final porId = <String, Map<String, dynamic>>{};
      for (final page in pages) {
        for (final t in (page['items'] as List? ?? [])) {
          final when = DateTime.tryParse(
            t['unlocked_at'] as String? ?? '',
          )?.toLocal();
          if (trofeuAtivo(t as Map) &&
              t['unlocked'] == true &&
              when != null &&
              !when.isBefore(widget.inicio) &&
              when.isBefore(widget.fim)) {
            porId[t['id']] = Map<String, dynamic>.from(t);
          }
        }
      }
      if (mounted && conta == ServicoArmazenamento.contaAtual) {
        setState(() {
          items = porId.values.toList()
            ..sort((a, b) => b['unlocked_at'].compareTo(a['unlocked_at']));
          erro = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => erro = 'Não foi possível consultar as conquistas do período.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 24),
      Text(widget.titulo, style: Theme.of(context).textTheme.titleLarge),
      if (erro != null)
        TextButton(onPressed: load, child: Text('$erro Tentar novamente'))
      else if (items == null)
        const LinearProgressIndicator()
      else if (items!.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: TextoStrider('Nenhum troféu conquistado neste período.'),
        )
      else
        DestaquesConquistas(items: items!),
    ],
  );
}

class ConquistasResultado extends StatefulWidget {
  const ConquistasResultado({super.key, required this.futuro, this.onExibidas});
  final Future<List<Map<String, dynamic>>> futuro;
  final ValueChanged<List<Map<String, dynamic>>>? onExibidas;
  @override
  State<ConquistasResultado> createState() => _ConquistasResultadoState();
}

class _ConquistasResultadoState extends State<ConquistasResultado> {
  List<Map<String, dynamic>>? items;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final resultado = await widget.futuro;
      if (!mounted) return;
      setState(() => items = resultado);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && resultado.isNotEmpty) widget.onExibidas?.call(resultado);
      });
    } catch (_) {
      if (mounted) setState(() => items = []);
    }
  }

  @override
  Widget build(BuildContext context) => items == null
      ? const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: TextoStrider(
            'Verificando conquistas…',
            style: TextStyle(fontSize: 12, color: Colors.white60),
          ),
        )
      : DestaquesConquistas(items: items!);
}
