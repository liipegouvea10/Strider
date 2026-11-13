import 'package:flutter/material.dart';
import '../servico_competicao.dart';
import '../servico_social.dart';
import '../ui/strider_ui.dart';
import '../ui/trofeu_premium.dart';

class TelaConquistas extends StatefulWidget {
  const TelaConquistas({super.key, this.service, this.localItems});
  final ServicoCompeticao? service;
  final List<Map<String, dynamic>>? localItems;
  @override
  State<TelaConquistas> createState() => _TelaConquistasState();
}

class _TelaConquistasState extends State<TelaConquistas> {
  List<Map<String, dynamic>>? _items;
  String _category = 'Todas';
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data =
          widget.localItems ??
          ((await (widget.service ?? ServicoCompeticao()).ler(
                    'strider_achievements',
                  ))['items']
                  as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
      if (mounted) {
        setState(() {
          _items = data;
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
    return Scaffold(
      appBar: AppBar(title: const Text('Suas Conquistas')),
      body: _items == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : TextButton(
                      onPressed: _load,
                      child: Text('$_error Tentar novamente'),
                    ),
            )
          : ListView(
              padding: const EdgeInsets.all(22),
              children: [
                const Text(
                  'CADA META.\nUM NOVO TROFÉU.',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${all.where((e) => e['unlocked'] == true).length} de ${all.length} conquistas desbloqueadas',
                  style: const TextStyle(color: StriderUI.amber),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  children:
                      [
                            'Todas',
                            ...all.map((e) => e['category'] as String).toSet(),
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
                          'lendario' => StriderUI.amber,
                          'epico' => const Color(0xFFA855F7),
                          'raro' => StriderUI.cyan,
                          'incomum' => StriderUI.green,
                          _ => const Color(0xFFCAD3DF),
                        };
                        return SizedBox(
                          width: width,
                          child: PremiumCard(
                            accent: unlocked ? color : const Color(0xFF353943),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                TrofeuPremium(unlocked: unlocked, color: color),
                                const SizedBox(height: 12),
                                Text(
                                  t['title'] as String,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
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
                                Text(
                                  unlocked ? 'DESBLOQUEADO' : 'EM CONQUISTA',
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
            ),
    );
  }
}
