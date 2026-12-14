import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'strider_ui.dart';

class BotaoSeguir extends StatelessWidget {
  const BotaoSeguir({super.key, required this.following, required this.onTap});
  final bool following;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: mensagemStrider(
      context,
      following ? 'Deixar de seguir' : 'Seguir corredor',
    ),
    child: BotaoRelevo(
      compacto: true,
      ativo: following,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Text(
          following
              ? '✓ ${mensagemStrider(context, 'Seguindo')}'
              : mensagemStrider(context, 'Seguir'),
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    ),
  );
}
