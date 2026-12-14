import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../servico_feed.dart';
import '../servico_social.dart';

bool podeOcultarDuelo(Map<String, dynamic> d) =>
    d['status'] == 'cancelled' ||
    (d['status'] == 'open' && d['opponent_id'] == null);

class DueloDeslizavel extends StatelessWidget {
  const DueloDeslizavel({
    super.key,
    required this.duelo,
    required this.child,
    required this.onExcluido,
  });
  final Map<String, dynamic> duelo;
  final Widget child;
  final VoidCallback onExcluido;
  @override
  Widget build(BuildContext context) {
    if (!podeOcultarDuelo(duelo)) return child;
    return Dismissible(
      key: ValueKey('duelo-${duelo['id']}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Colors.red.shade900,
          borderRadius: BorderRadius.circular(24),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        final confirmou = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const TextoStrider('Excluir duelo'),
            content: const TextoStrider(
              'Tem certeza que deseja excluir este duelo?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const TextoStrider('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                child: const TextoStrider('Excluir'),
              ),
            ],
          ),
        );
        if (confirmou != true) return false;
        try {
          await ServicoFeed().chamar('strider_hide_duel', {
            'p_duel': duelo['id'],
          });
          return true;
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
          }
          return false;
        }
      },
      onDismissed: (_) => onExcluido(),
      child: child,
    );
  }
}
