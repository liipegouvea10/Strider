import 'package:flutter/material.dart';

import '../l10n/texto_strider.dart';
import 'strider_ui.dart';

enum PercursoFeed {
  mapa('Mapa real', Icons.satellite_alt_outlined),
  tracado('Só traçado', Icons.route_outlined),
  oculto('Sem percurso', Icons.visibility_off_outlined);

  const PercursoFeed(this.rotulo, this.icone);
  final String rotulo;
  final IconData icone;
}

class SeletorPercursoFeed extends StatelessWidget {
  const SeletorPercursoFeed({
    super.key,
    required this.valor,
    required this.onChanged,
    this.permitirOcultar = false,
  });

  final PercursoFeed valor;
  final ValueChanged<PercursoFeed>? onChanged;
  final bool permitirOcultar;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextoStrider(
        'Percurso no Feed',
        style: Theme.of(context).textTheme.titleSmall,
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final opcao in PercursoFeed.values)
            if (opcao != PercursoFeed.oculto || permitirOcultar)
              ChoiceChip(
                avatar: Icon(
                  opcao.icone,
                  size: 17,
                  color: opcao == valor && onChanged != null
                      ? StriderUI.activeText
                      : StriderUI.secondary,
                ),
                label: TextoStrider(opcao.rotulo),
                selected: opcao == valor,
                showCheckmark: false,
                onSelected: onChanged == null ? null : (_) => onChanged!(opcao),
              ),
        ],
      ),
      const SizedBox(height: 6),
      TextoStrider(switch (valor) {
        PercursoFeed.mapa =>
          'Mostra o mapa de satélite com a rota. O início e o fim ficam ocultos.',
        PercursoFeed.tracado =>
          'Mostra só o desenho da rota, com o início e o fim ocultos.',
        PercursoFeed.oculto => 'A publicação fica sem mapa e sem traçado.',
      }, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
