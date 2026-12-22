import 'package:flutter/material.dart';
import 'package:strider/l10n/texto_strider.dart';

import '../modelos/recordes_pessoais.dart';
import '../servico_armazenamento.dart';
import 'detalhes_corrida.dart';

class TelaRecordesPessoais extends StatefulWidget {
  const TelaRecordesPessoais({super.key});

  @override
  State<TelaRecordesPessoais> createState() => _TelaRecordesPessoaisState();
}

class _TelaRecordesPessoaisState extends State<TelaRecordesPessoais> {
  late final _historico = ServicoArmazenamento.carregarCorridas();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const TextoStrider('Recordes pessoais')),
    body: FutureBuilder(
      future: _historico,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: TextoStrider('Não foi possível carregar os recordes.'),
          );
        }
        final corridas = snapshot.data;
        if (corridas == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final melhores = <int, (EsforcoRp, Map<String, dynamic>)>{};
        for (final corrida in corridas) {
          for (final marca in esforcosDaAtividade(corrida)) {
            final anterior = melhores[marca.metros]?.$1;
            if (anterior == null || marca.ms <= anterior.ms) {
              melhores[marca.metros] = (marca, corrida);
            }
          }
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (final metros in EsforcoRp.distancias)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.military_tech_outlined,
                  color: Color(0xFFF4CD79),
                ),
                title: Text(distanciaRp(metros)),
                subtitle: switch (melhores[metros]) {
                  (final marca, final corrida) => Text(
                    [
                      tempoRp(marca.ms),
                      ritmoRp(marca),
                      if (DateTime.tryParse(corrida['data'] as String? ?? '')
                          case final data?)
                        MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(data.toLocal()),
                    ].join(' · '),
                  ),
                  null => const TextoStrider('Aguardando primeira marca'),
                },
                trailing: melhores.containsKey(metros)
                    ? const Icon(Icons.chevron_right)
                    : null,
                onTap: !melhores.containsKey(metros)
                    ? null
                    : () {
                        final (_, corrida) = melhores[metros]!;
                        Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => DetalhesCorrida(
                              corrida,
                              recordesLocais: recordesDaAtividade(
                                corridas,
                                corrida['id'] as String,
                              ),
                            ),
                          ),
                        );
                      },
              ),
          ],
        );
      },
    ),
  );
}
