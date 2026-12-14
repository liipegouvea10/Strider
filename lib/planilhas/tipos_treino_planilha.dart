import 'package:flutter/material.dart';

import '../l10n/texto_strider.dart';
import '../ui/strider_ui.dart';

const tiposDaPlanilha = <String, String>{
  'Corrida leve':
      'Uma corrida contínua em ritmo confortável, com esforço controlado.',
  'Corrida e caminhada': 'Blocos curtos de corrida alternados com caminhada.',
  'Fartlek': 'Você alterna trechos mais rápidos com recuperação em ritmo leve.',
  'Intervalado':
      'Você repete blocos de esforço e de recuperação com duração ou distância definidas.',
  'Longão':
      'Uma sessão mais longa do plano, feita em ritmo confortável conforme as etapas.',
  'Recuperação':
      'Uma sessão curta de movimento leve entre treinos mais exigentes.',
  'Recuperação leve':
      'Uma sessão com o bloco principal reduzido e ritmo confortável ou caminhada.',
};

class SobreTreinoPlanilha extends StatelessWidget {
  const SobreTreinoPlanilha({super.key, required this.tipo});
  final String tipo;

  @override
  Widget build(BuildContext context) => PremiumCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.info_outline_rounded, color: Color(0xFFC1C1C1)),
            const SizedBox(width: 8),
            Expanded(
              child: TextoStrider(
                'Sobre o treino',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextoStrider(
          tiposDaPlanilha[tipo] ??
              'Veja a duração e a distância de cada etapa para seguir este treino.',
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => const TelaTiposTreino()),
          ),
          child: const TextoStrider('Ver tipos de treino'),
        ),
      ],
    ),
  );
}

class TelaTiposTreino extends StatelessWidget {
  const TelaTiposTreino({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const TextoStrider('Tipos de treino')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        for (final tipo in tiposDaPlanilha.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PremiumCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextoStrider(
                    tipo.key,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  TextoStrider(tipo.value),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
