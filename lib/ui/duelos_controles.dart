import 'botao_seguir.dart';
import 'package:flutter/material.dart';

class FiltrosDuelos extends StatelessWidget {
  const FiltrosDuelos({
    super.key,
    required this.valor,
    required this.onChanged,
  });
  final String valor;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final item in const {
          'open': 'Vagas abertas',
          'mine': 'Meus duelos',
          'all': 'Todos',
        }.entries)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              visualDensity: VisualDensity.compact,
              showCheckmark: false,
              side: BorderSide.none,
              label: Text(item.value),
              selected: valor == item.key,
              onSelected: (_) => onChanged(item.key),
            ),
          ),
      ],
    ),
  );
}

class BotaoAmizadeDuelo extends StatelessWidget {
  const BotaoAmizadeDuelo({
    super.key,
    required this.relacao,
    required this.ocupado,
    required this.onPressed,
  });
  final String relacao;
  final bool ocupado;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => BotaoSeguir(
    following: relacao == 'following',
    discreto: true,
    onTap: ocupado ? null : onPressed,
  );
}
