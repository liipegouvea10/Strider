import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'strider_ui.dart';

Future<bool> confirmarDeixarDeSeguir(
  BuildContext context, {
  String? nome,
  String? avatar,
  String? moldura,
}) async {
  final corredor = nome?.trim();
  return await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: StriderUI.surface,
        builder: (sheet) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    StriderAvatar(
                      avatar: avatar ?? '🏃',
                      frameId: moldura,
                      radius: 20,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        corredor == null || corredor.isEmpty
                            ? mensagemStrider(sheet, 'Deixar de seguir?')
                            : mensagemStrider(
                                sheet,
                                'Deixar de seguir {name}?',
                                {'name': corredor},
                              ),
                        style: Theme.of(sheet).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                OutlinedButton(
                  onPressed: () => Navigator.pop(sheet, false),
                  child: const TextoStrider('Continuar seguindo'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(sheet, true),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFFF8181),
                    minimumSize: const Size(0, 48),
                  ),
                  child: const TextoStrider('Deixar de seguir'),
                ),
              ],
            ),
          ),
        ),
      ) ==
      true;
}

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
