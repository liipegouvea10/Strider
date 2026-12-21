import 'package:strider/l10n/texto_strider.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'coach_voz.dart';
import '../ui/strider_ui.dart';

class BotaoCoachVoz extends StatelessWidget {
  const BotaoCoachVoz({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: CoachVoz.instance,
    builder: (_, _) {
      final c = CoachVoz.instance;
      return IconButton(
        tooltip: mensagemStrider(
          context,
          c.ativa ? 'Silenciar coach de voz' : 'Ativar coach de voz',
        ),
        onPressed: () => unawaited(c.definirAtiva(!c.ativa)),
        icon: Icon(
          c.ativa ? Icons.volume_up_outlined : Icons.volume_off_outlined,
          color: c.ativa ? StriderUI.activeText : Colors.white54,
        ),
      );
    },
  );
}

class PreferenciaCoachVoz extends StatefulWidget {
  const PreferenciaCoachVoz({super.key, this.compacta = false});
  final bool compacta;
  @override
  State<PreferenciaCoachVoz> createState() => _PreferenciaCoachVozState();
}

class _PreferenciaCoachVozState extends State<PreferenciaCoachVoz> {
  @override
  void initState() {
    super.initState();
    unawaited(CoachVoz.instance.preparar());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: CoachVoz.instance,
    builder: (_, _) {
      final c = CoachVoz.instance;
      final idioma = IdiomaInterface.de(context).languageCode;
      return SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        secondary: BadgeRelevo(
          padding: EdgeInsets.all(widget.compacta ? 5 : 10),
          child: Icon(
            Icons.record_voice_over_outlined,
            size: widget.compacta ? 20 : 24,
            color: StriderUI.activeText,
          ),
        ),
        title: const TextoStrider('Coach de voz'),
        subtitle: TextoStrider(
          c.carregada && !c.disponivel
              ? idioma == 'pt'
                    ? 'Instale a voz português (Brasil) no aparelho para usar offline.'
                    : 'Instale uma voz no idioma selecionado para usar offline.'
              : switch (idioma) {
                  'en' => 'Inglês · anúncios por km e eventos',
                  'es' => 'Espanhol · anúncios por km e eventos',
                  _ => 'Português (Brasil) · anúncios por km e eventos',
                },
        ),
        value: c.ativa,
        onChanged: (v) => unawaited(c.definirAtiva(v)),
      );
    },
  );
}
