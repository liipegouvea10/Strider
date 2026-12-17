import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:strider/l10n/texto_strider.dart';
import 'cores_strider.dart';
import 'strider_ui.dart';

class ArenaConvitesCard extends StatefulWidget {
  const ArenaConvitesCard({
    super.key,
    required this.onConvidar,
    required this.onWhatsApp,
    required this.onCopiar,
  });

  final Future<void> Function(BuildContext) onConvidar, onWhatsApp, onCopiar;

  @override
  State<ArenaConvitesCard> createState() => _ArenaConvitesCardState();
}

class _ArenaConvitesCardState extends State<ArenaConvitesCard> {
  bool _ocupado = false;

  Future<void> _executar(Future<void> Function(BuildContext) acao) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      await acao(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: TextoStrider(
              'Não foi possível preparar o convite. Tente novamente.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => PremiumCard(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextoStrider(
          'Convidar para duelo',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(
            Icons.person_add_alt_1_outlined,
            color: verdeStrider,
          ),
          title: const TextoStrider('Convidar no Strider'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _ocupado ? null : () => _executar(widget.onConvidar),
        ),
        const Divider(height: 1),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: _ocupado ? null : () => _executar(widget.onWhatsApp),
              icon: const FaIcon(
                FontAwesomeIcons.whatsapp,
                size: 17,
                color: verdeStrider,
              ),
              label: const Text('WhatsApp'),
            ),
            TextButton.icon(
              onPressed: _ocupado ? null : () => _executar(widget.onCopiar),
              icon: const Icon(Icons.link, size: 18),
              label: const TextoStrider('Copiar link'),
            ),
          ],
        ),
      ],
    ),
  );
}
