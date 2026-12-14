import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'strider_ui.dart';

class ConviteAmigosSheet extends StatefulWidget {
  const ConviteAmigosSheet({super.key, required this.onCompartilhar});
  final Future<void> Function(BuildContext origin) onCompartilhar;

  @override
  State<ConviteAmigosSheet> createState() => _ConviteAmigosSheetState();
}

class _ConviteAmigosSheetState extends State<ConviteAmigosSheet> {
  bool _sharing = false;

  Future<void> _share(BuildContext origin) async {
    setState(() => _sharing = true);
    try {
      await widget.onCompartilhar(origin);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: TextoStrider(
              'Não foi possível compartilhar. Tente novamente.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextoStrider(
            'Sua rede de corrida',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          Builder(
            builder: (origin) => FilledButton.icon(
              onPressed: _sharing ? null : () => _share(origin),
              icon: const Icon(Icons.share_outlined, size: 20),
              label: Text(
                _sharing ? 'Abrindo…' : 'Convidar via Link / WhatsApp',
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.people_outline, color: StriderUI.primary),
            title: const TextoStrider('Encontrar corredores'),
            trailing: const Icon(Icons.chevron_right, size: 20),
            onTap: () => Navigator.pop(context, 'amigos'),
          ),
        ],
      ),
    ),
  );
}
