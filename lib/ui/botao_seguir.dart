import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'strider_ui.dart';

class BotaoSeguir extends StatelessWidget {
  const BotaoSeguir({
    super.key,
    required this.following,
    required this.onTap,
    this.discreto = false,
  });
  final bool following, discreto;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: mensagemStrider(
      context,
      following ? 'Deixar de seguir' : 'Seguir corredor',
    ),
    child: discreto
        ? TextButton.icon(
            onPressed: onTap,
            style: TextButton.styleFrom(
              foregroundColor: following
                  ? StriderUI.secondary
                  : StriderUI.activeText,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              iconSize: 15,
            ),
            icon: Icon(
              following ? Icons.check_rounded : Icons.person_add_alt_1_outlined,
              color: onTap != null && following ? StriderUI.activeText : null,
            ),
            label: TextoStrider(following ? 'Seguindo' : 'Seguir'),
          )
        : BotaoRelevo(
            compacto: true,
            ativo: following,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Text(
                following
                    ? '✓ ${mensagemStrider(context, 'Seguindo')}'
                    : mensagemStrider(context, 'Seguir'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
  );
}
