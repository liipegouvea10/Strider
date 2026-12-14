import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../servico_competicao.dart';
import '../servico_armazenamento.dart';
import 'strider_ui.dart';

const trofeusCorrida = <Map<String, String>>[
  {
    'id': 'rpg_sunrise',
    'title': 'Despertar do Sol',
    'description': 'Conclua entre 05h00 e 06h59.',
  },
  {
    'id': 'rpg_night',
    'title': 'Sombra da Noite',
    'description': 'Conclua a partir das 22h00.',
  },
  {
    'id': 'rpg_storm',
    'title': 'Senhor da Tempestade',
    'description': 'Chuva ou trovoada confirmada no treino.',
  },
  {
    'id': 'rpg_weekend',
    'title': 'Guerreiro de Fim de Semana',
    'description': '10 km em um mesmo sábado e domingo.',
  },
  {
    'id': 'rpg_streak',
    'title': 'A Máquina',
    'description': 'Corra em 7 dias consecutivos.',
  },
  {
    'id': 'rpg_wind',
    'title': 'Pé de Vento',
    'description': 'Pelo menos 3 km com pace até 4:30/km.',
  },
];

class PrateleiraTrofeus extends StatefulWidget {
  const PrateleiraTrofeus({
    super.key,
    this.visitante = false,
    this.revisao = 0,
    this.service,
  });
  final bool visitante;
  final int revisao;
  final ServicoCompeticao? service;
  @override
  State<PrateleiraTrofeus> createState() => _PrateleiraTrofeusState();
}

class _PrateleiraTrofeusState extends State<PrateleiraTrofeus> {
  final _desbloqueados = <String>{};
  bool _loading = false;
  bool _recarregarDepois = false;
  String? _erro;
  @override
  void initState() {
    super.initState();
    ServicoArmazenamento.estadoSync.addListener(_sync);
    _load();
  }

  void _sync() {
    final sync = ServicoArmazenamento.estadoSync.value;
    if (!sync.sincronizando && sync.pendentes == 0) {
      _load();
    }
  }

  @override
  void dispose() {
    ServicoArmazenamento.estadoSync.removeListener(_sync);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant PrateleiraTrofeus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revisao != widget.revisao ||
        oldWidget.visitante != widget.visitante) {
      _load();
    }
  }

  Future<void> _load() async {
    if (widget.visitante) return;
    if (_loading) {
      _recarregarDepois = true;
      return;
    }
    setState(() {
      _loading = true;
      _erro = null;
    });
    try {
      final data = await (widget.service ?? ServicoCompeticao()).ler(
        'strider_rpg_trophies',
      );
      final items = List<Map<String, dynamic>>.from(
        (data['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
      );
      if (mounted) {
        setState(() {
          _desbloqueados.clear();
          _desbloqueados.addAll(
            items
                .where((e) => e['unlocked'] == true)
                .map((e) => e['id'] as String),
          );
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _erro = 'Não foi possível atualizar os troféus.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
      if (mounted && _recarregarDepois) {
        _recarregarDepois = false;
        await _load();
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const Expanded(
            child: TextoStrider(
              'PRATELEIRA DE TROFÉUS',
              style: TextStyle(
                fontFamily: StriderUI.font,
                fontFeatures: [FontFeature.tabularFigures()],
                fontWeight: FontWeight.w700,
                fontSize: 14,
                letterSpacing: 1,
              ),
            ),
          ),
          if (!widget.visitante)
            IconButton(
              tooltip: 'Atualizar troféus',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh, size: 19),
            ),
        ],
      ),
      Text(
        widget.visitante
            ? 'Entre na sua conta para conquistar e salvar suas medalhas.'
            : '${_desbloqueados.length} de 6 medalhas conquistadas',
        style: const TextStyle(color: Colors.white60, fontSize: 12),
      ),
      if (_loading)
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: LinearProgressIndicator(),
        ),
      if (_erro != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            _erro!,
            style: const TextStyle(color: StriderUI.emphasis, fontSize: 12),
          ),
        ),
      const SizedBox(height: 16),
      LayoutBuilder(
        builder: (context, box) {
          final cols = box.maxWidth >= 500
              ? 3
              : MediaQuery.textScalerOf(context).scale(12) > 18
              ? 1
              : 2;
          final width = (box.maxWidth - (cols - 1) * 10) / cols;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: trofeusCorrida.map((t) {
              final id = t['id']!, unlocked = _desbloqueados.contains(id);
              final (icon, color) = switch (id) {
                'rpg_sunrise' => (Icons.wb_twilight, StriderUI.emphasis),
                'rpg_night' => (
                  Icons.nightlight_round,
                  const Color(0xFFB2B2B2),
                ),
                'rpg_storm' => (Icons.thunderstorm_outlined, StriderUI.secondary),
                'rpg_weekend' => (Icons.weekend_outlined, StriderUI.primary),
                'rpg_streak' => (
                  Icons.local_fire_department_outlined,
                  const Color(0xFFA0A0A0),
                ),
                _ => (Icons.air, const Color(0xFFD3D3D3)),
              };
              return SizedBox(
                width: width,
                child: Semantics(
                  label:
                      '${t['title']}: ${unlocked ? 'conquistado' : 'bloqueado'}',
                  child: PremiumCard(
                    accent: unlocked ? color : Colors.white24,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Container(
                          width: 62,
                          height: 62,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: unlocked ? color : Colors.white24,
                            ),
                            gradient: RadialGradient(
                              colors: [
                                color.withValues(alpha: unlocked ? .22 : .04),
                                StriderUI.surface,
                              ],
                            ),
                            boxShadow: unlocked
                                ? [
                                    BoxShadow(
                                      color: color.withValues(alpha: .16),
                                      blurRadius: 18,
                                    ),
                                  ]
                                : [],
                          ),
                          child: Icon(
                            unlocked ? icon : Icons.lock_outline,
                            color: unlocked ? color : Colors.white30,
                            size: 29,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          t['title']!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: unlocked ? Colors.white : Colors.white54,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          t['description']!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white54,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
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
}
