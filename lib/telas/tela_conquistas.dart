import 'package:strider/l10n/texto_strider.dart';
import '../modelos/modelo_trofeu.dart';
import '../conquistas_recentes.dart';
import '../ui/prateleira_trofeus.dart';
import '../servico_armazenamento.dart';
import 'package:flutter/material.dart';
import '../servico_competicao.dart';
import '../servico_social.dart';
import '../ui/strider_ui.dart';
import '../ui/trofeu_premium.dart';

class TelaConquistas extends StatefulWidget {
  const TelaConquistas({
    super.key,
    this.service,
    this.localItems,
    this.embedded = false,
    this.visitante = false,
    this.catalogoCompleto = false,
    this.somenteLeitura = false,
  });
  final bool embedded, visitante;
  final bool catalogoCompleto, somenteLeitura;
  final ServicoCompeticao? service;
  final List<Map<String, dynamic>>? localItems;
  @override
  State<TelaConquistas> createState() => _TelaConquistasState();
}

class _TelaConquistasState extends State<TelaConquistas> {
  List<Map<String, dynamic>>? _items;
  String _category = 'Todas';
  String? _error;
  late final _recentes = ConquistasRecentes.para(
    ServicoArmazenamento.contaAtual,
  );
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      if (!widget.somenteLeitura) await _recentes.carregar();
      final service = widget.service ?? ServicoCompeticao();
      final base =
          widget.localItems ??
          List<Map<String, dynamic>>.from(
            (await service.ler('strider_achievements'))['items'],
          );
      final shelf = widget.catalogoCompleto
          ? <Map<String, dynamic>>[]
          : widget.visitante || widget.localItems != null
          ? [
              for (final t in trofeusCorrida)
                <String, dynamic>{...t, 'unlocked': false, 'rarity': 'raro'},
            ]
          : List<Map<String, dynamic>>.from(
              (await service.ler('strider_rpg_trophies'))['items'],
            );
      final byId = <String, Map<String, dynamic>>{
        for (final t in base) t['id'] as String: Map<String, dynamic>.from(t),
        for (final t in shelf)
          t['id'] as String: {...t, 'category': 'Prateleira'},
      };
      final data = byId.values.where(trofeuAtivo).toList();
      if (mounted) {
        final novos = widget.somenteLeitura
            ? <String>{}
            : _recentes.idsRecentes;
        final ordenados = List<Map<String, dynamic>>.from(data);
        ordenados.sort(
          (a, b) => (novos.contains(b['id']) ? 1 : 0).compareTo(
            novos.contains(a['id']) ? 1 : 0,
          ),
        );
        setState(() {
          _items = ordenados;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ServicoSocial.erro(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _items ?? [];
    final filtered = all.where(
      (e) => _category == 'Todas' || e['category'] == _category,
    );
    final content = _items == null
        ? Center(
            child: _error == null
                ? const CircularProgressIndicator()
                : TextButton(
                    onPressed: _load,
                    child: Text('$_error Tentar novamente'),
                  ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TextoStrider(
                'CADA META.\nUM NOVO TROFÉU.',
                style: TextStyle(
                  fontFamily: StriderUI.font,
                  fontFeatures: [FontFeature.tabularFigures()],
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${all.where((e) => e['unlocked'] == true).length} de ${all.length} ${widget.somenteLeitura ? 'troféus conquistados' : 'conquistas desbloqueadas'}',
                style: const TextStyle(color: StriderUI.emphasis),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                children:
                    [
                          'Todas',
                          'Corridas',
                          'Distância',
                          'Velocidade',
                          'Duelos',
                          'Prateleira',
                          ...all
                              .map((e) => e['category'] as String)
                              .where(
                                (c) => ![
                                  'Corridas',
                                  'Distância',
                                  'Velocidade',
                                  'Duelos',
                                  'Prateleira',
                                ].contains(c),
                              )
                              .toSet(),
                        ]
                        .map(
                          (c) => ChoiceChip(
                            label: Text(c),
                            selected: _category == c,
                            onSelected: (_) => setState(() => _category = c),
                          ),
                        )
                        .toList(),
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, box) {
                  final cols =
                      box.maxWidth >= 320 &&
                          MediaQuery.textScalerOf(context).scale(12) < 17
                      ? 2
                      : 1;
                  final width = (box.maxWidth - (cols - 1) * 12) / cols;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: filtered.map((t) {
                      final unlocked = t['unlocked'] == true;
                      final color = switch (t['rarity']) {
                        'lendario' => StriderUI.emphasis,
                        'epico' => const Color(0xFF828282),
                        'raro' => StriderUI.secondary,
                        'incomum' => StriderUI.primary,
                        _ => const Color(0xFFD3D3D3),
                      };
                      return SizedBox(
                        width: width,
                        child: PremiumCard(
                          accent: unlocked ? color : const Color(0xFF393939),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              if (t['category'] == 'Prateleira')
                                Icon(
                                  switch (t['id']) {
                                    'rpg_sunrise' => Icons.wb_twilight,
                                    'rpg_night' => Icons.nightlight_round,
                                    'rpg_storm' => Icons.thunderstorm_outlined,
                                    'rpg_weekend' => Icons.weekend_outlined,
                                    'rpg_streak' =>
                                      Icons.local_fire_department_outlined,
                                    _ => Icons.air,
                                  },
                                  size: 62,
                                  color: unlocked
                                      ? color
                                      : Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant
                                            .withValues(alpha: .4),
                                )
                              else
                                TrofeuPremium(unlocked: unlocked, color: color),
                              const SizedBox(height: 12),
                              Text(
                                t['title'] as String,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: StriderUI.font,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  fontWeight: FontWeight.w700,
                                  color: unlocked
                                      ? Colors.white
                                      : Colors.white38,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                t['description'] as String,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white54,
                                ),
                              ),
                              const SizedBox(height: 10),
                              if (!unlocked)
                                const Icon(
                                  Icons.lock_outline,
                                  size: 16,
                                  color: Colors.white38,
                                ),
                              Text(
                                unlocked
                                    ? (!widget.somenteLeitura &&
                                              _recentes.idsRecentes.contains(
                                                t['id'],
                                              )
                                          ? 'NOVO · DESBLOQUEADO'
                                          : 'DESBLOQUEADO')
                                    : 'EM CONQUISTA',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: unlocked ? color : Colors.white24,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 24),
            ],
          );
    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(title: const TextoStrider('Suas Conquistas')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: content,
      ),
    );
  }
}
