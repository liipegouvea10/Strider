import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/texto_strider.dart';
import 'cores_strider.dart';
import 'moldura_premium.dart';
import 'strider_ui.dart';

const moldurasClan = [
  EstiloMoldura(
    'clan_uniao',
    'União',
    km: 250,
    principal: Color(0xFF20D978),
    luz: Color(0xFFBDFFDA),
    sombra: Color(0xFF207F57),
  ),
  EstiloMoldura(
    'clan_pulso',
    'Pulso',
    km: 500,
    efeito: EfeitoMoldura.aura,
    principal: Color(0xFF25BFFF),
    luz: Color(0xFFBEF5FF),
    sombra: Color(0xFF5345BD),
  ),
  EstiloMoldura(
    'clan_forja',
    'Forja',
    km: 1000,
    efeito: EfeitoMoldura.chamas,
    principal: Color(0xFFE8954B),
    luz: Color(0xFFFFDE9A),
    sombra: Color(0xFF9E4126),
  ),
  EstiloMoldura(
    'clan_aurora',
    'Aurora',
    km: 2500,
    efeito: EfeitoMoldura.aura,
    principal: Color(0xFF55E7B3),
    luz: Color(0xFFC7FFE6),
    sombra: Color(0xFFA66CF1),
  ),
  EstiloMoldura(
    'clan_legado',
    'Legado',
    km: 5000,
    efeito: EfeitoMoldura.cristais,
    principal: Color(0xFF45DAA3),
    luz: Color(0xFFFFE3A1),
    sombra: Color(0xFF997039),
  ),
];

EstiloMoldura? molduraEquipadaClan(Map<String, dynamic> clan) =>
    moldurasClan.where((f) => f.id == clan['equipped_clan_frame']).firstOrNull;

class AvatarClan extends StatelessWidget {
  const AvatarClan({
    super.key,
    required this.clan,
    this.radius = 25,
    this.estilo,
    this.animada = false,
    this.cor = StriderUI.primary,
  });

  final Map<String, dynamic> clan;
  final double radius;
  final EstiloMoldura? estilo;
  final bool animada;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    final foto = clan['photo_path'];
    return StriderAvatar(
      avatar: foto is String && foto.isNotEmpty ? 'photo:$foto' : '⚡',
      radius: radius,
      frame: cor,
      estiloMoldura: estilo ?? molduraEquipadaClan(clan),
      animarMoldura: animada,
    );
  }
}

String _numero(BuildContext context, num km) => NumberFormat.decimalPattern(
  IdiomaInterface.de(context).toLanguageTag(),
).format(km);

class ProgressoMoldurasClan extends StatelessWidget {
  const ProgressoMoldurasClan({
    super.key,
    required this.clan,
    required this.km,
    required this.onAbrir,
    this.conquistada,
  });

  final Map<String, dynamic> clan;
  final num km;
  final VoidCallback onAbrir;
  final EstiloMoldura? conquistada;

  @override
  Widget build(BuildContext context) {
    final proxima = moldurasClan.where((m) => m.km! > km).firstOrNull;
    final marco = conquistada ?? proxima ?? moldurasClan.last;
    final meta = marco.km!;
    final completa = proxima == null;
    final titulo = conquistada != null
        ? mensagemStrider(context, 'Moldura conquistada!')
        : mensagemStrider(
            context,
            completa ? 'Coleção completa' : 'Próxima moldura',
          );
    final metros = completa && conquistada == null
        ? '${_numero(context, km.floor())} km'
        : '${_numero(context, km.floor())} / ${_numero(context, meta)} km';

    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onAbrir,
        child: PremiumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titulo,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 3),
                        TextoStrider(
                          marco.nome,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  AvatarClan(clan: clan, radius: 22, estilo: marco),
                  const SizedBox(width: 14),
                  const Icon(
                    Icons.chevron_right,
                    color: Colors.white70,
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                metros,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (km / meta).clamp(0.0, 1.0).toDouble(),
                semanticsLabel: titulo,
                minHeight: 7,
                borderRadius: const BorderRadius.all(Radius.circular(12)),
                backgroundColor: const Color(0xFF333333),
                color: verdeStrider,
              ),
              const SizedBox(height: 8),
              if (conquistada != null || completa)
                const TextoStrider(
                  'Ver molduras do clã',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                )
              else
                Text(
                  mensagemStrider(
                    context,
                    'Faltam {km} km para o clã conquistar',
                    {'km': _numero(context, (meta - km).ceil())},
                  ),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ColecaoMoldurasClan extends StatefulWidget {
  const ColecaoMoldurasClan({
    super.key,
    required this.clan,
    required this.km,
    required this.onEquipar,
  });

  final Map<String, dynamic> clan;
  final num km;
  final Future<void> Function(String?)? onEquipar;

  @override
  State<ColecaoMoldurasClan> createState() => _ColecaoMoldurasClanState();
}

class _ColecaoMoldurasClanState extends State<ColecaoMoldurasClan> {
  String? _salvando;
  String? _erro;
  bool _ocupado = false;

  Future<void> _equipar(String? id) async {
    final equipar = widget.onEquipar;
    if (_ocupado || equipar == null) return;
    setState(() {
      _ocupado = true;
      _salvando = id;
      _erro = null;
    });
    try {
      await equipar(id);
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _salvando = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _salvando = null;
        _erro = 'Não foi possível equipar a moldura. Tente novamente.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final atual = molduraEquipadaClan(widget.clan);
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          TextoStrider(
            'Molduras do clã',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          for (final moldura in moldurasClan)
            Builder(
              builder: (context) {
                final equipada = atual == moldura;
                final conquistada = widget.km >= moldura.km!;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: AvatarClan(
                    clan: widget.clan,
                    radius: 22,
                    estilo: moldura,
                    animada: true,
                  ),
                  title: TextoStrider(moldura.nome),
                  subtitle: Text('${_numero(context, moldura.km!)} km'),
                  trailing: equipada
                      ? const Icon(
                          Icons.check_circle_outline,
                          color: verdeStrider,
                          semanticLabel: 'Equipada',
                        )
                      : !conquistada
                      ? const Icon(
                          Icons.lock_outline,
                          color: Colors.white54,
                          semanticLabel: 'Bloqueada',
                        )
                      : widget.onEquipar == null
                      ? const TextoStrider('Conquistada')
                      : TextButton(
                          onPressed: _ocupado
                              ? null
                              : () => _equipar(moldura.id),
                          child: TextoStrider(
                            _salvando == moldura.id ? 'Equipando…' : 'Equipar',
                          ),
                        ),
                );
              },
            ),
          if (atual != null && widget.onEquipar != null)
            TextButton(
              onPressed: _ocupado ? null : () => _equipar(null),
              child: const TextoStrider('Remover moldura'),
            ),
          if (_erro != null)
            TextoStrider(
              _erro!,
              style: const TextStyle(color: Colors.redAccent),
            ),
        ],
      ),
    );
  }
}
