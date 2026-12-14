import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../servico_armazenamento.dart';
import '../servico_social.dart';

class AtividadeDeslizavel extends StatefulWidget {
  const AtividadeDeslizavel({
    super.key,
    required this.corrida,
    required this.child,
    required this.onExcluir,
  });
  final Map<String, dynamic> corrida;
  final Widget child;
  final Future<void> Function() onExcluir;
  @override
  State<AtividadeDeslizavel> createState() => _AtividadeDeslizavelState();
}

class _AtividadeDeslizavelState extends State<AtividadeDeslizavel> {
  bool busy = false;
  Future<bool> excluir() async {
    if (busy) return false;
    busy = true;
    final conta = ServicoArmazenamento.contaAtual;
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: const TextoStrider(
            'Tem certeza que deseja excluir esta atividade?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const TextoStrider('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const TextoStrider(
                'Excluir',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
        ),
      );
      if (ok != true || !mounted || ServicoArmazenamento.contaAtual != conta) {
        return false;
      }
      final id = widget.corrida['id'] as String;
      if (conta != 'visitante') {
        await ServicoSocial.instance.client.rpc(
          'strider_hide_activity',
          params: {'p_run': id},
        );
      }
      if (ServicoArmazenamento.contaAtual != conta) {
        throw StateError('A conta mudou.');
      }
      await ServicoArmazenamento.ocultarAtividade(id);
      if (mounted) await widget.onExcluir();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    } finally {
      busy = false;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Dismissible(
    key: ValueKey(widget.corrida['id']),
    direction: DismissDirection.endToStart,
    confirmDismiss: (_) => excluir(),
    background: Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: .15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Icon(Icons.delete_outline, color: Colors.redAccent),
    ),
    child: widget.child,
  );
}
