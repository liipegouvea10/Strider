import 'package:strider/l10n/texto_strider.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'coach_voz.dart';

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
          color: c.ativa
              ? Theme.of(context).colorScheme.primary
              : Colors.white54,
        ),
      );
    },
  );
}

class PreferenciaCoachVoz extends StatefulWidget {
  const PreferenciaCoachVoz({super.key});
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
        secondary: const Icon(Icons.record_voice_over_outlined),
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
