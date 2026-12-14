import 'package:flutter/material.dart';
import '../l10n/texto_strider.dart';
import 'strider_ui.dart';

/// Grouped account links reuse the existing destinations and their permissions.
class GrupoMinhaConta extends StatelessWidget {
  const GrupoMinhaConta({
    super.key,
    required this.titulo,
    required this.children,
  });
  final String titulo;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
          child: TextoStrider(
            titulo,
            style: const TextStyle(
              fontSize: 11,
              color: StriderUI.secondary,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
        ),
        PremiumCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Divider(height: 1),
                  ),
                children[i],
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class ItemMinhaConta extends StatelessWidget {
  const ItemMinhaConta({
    super.key,
    required this.titulo,
    required this.icone,
    this.onTap,
    this.leading,
    this.emBreve = false,
  });
  final String titulo;
  final IconData icone;
  final VoidCallback? onTap;
  final Widget? leading;
  final bool emBreve;
  @override
  Widget build(BuildContext context) => ListTile(
    minVerticalPadding: 14,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    minLeadingWidth: 28,
    leading: SizedBox.square(
      dimension: 30,
      child: Center(
        child: leading ?? Icon(icone, color: Colors.white, size: 23),
      ),
    ),
    title: TextoStrider(
      titulo,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
    trailing: emBreve
        ? const TextoStrider(
            'Em breve',
            style: TextStyle(fontSize: 11, color: StriderUI.secondary),
          )
        : const Icon(Icons.chevron_right, size: 20),
    onTap: emBreve ? null : onTap,
  );
}
