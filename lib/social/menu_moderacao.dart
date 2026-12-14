import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../servico_feed.dart';
import '../servico_social.dart';

class MenuModeracao extends StatefulWidget {
  const MenuModeracao({
    super.key,
    required this.service,
    required this.tipo,
    required this.id,
    required this.autor,
    required this.rotulo,
    this.aoBloquear,
  });

  final ServicoFeed service;
  final String tipo, id, autor, rotulo;
  final VoidCallback? aoBloquear;

  @override
  State<MenuModeracao> createState() => _MenuModeracaoState();
}

class _MenuModeracaoState extends State<MenuModeracao> {
  bool _ocupado = false;

  Future<String?> _motivo() => showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: TextoStrider('Por que você está denunciando?'),
          ),
          for (final motivo in [
            'Conteúdo inadequado',
            'Assédio ou discurso de ódio',
            'Spam ou fraude',
            'Outro',
          ])
            ListTile(
              title: Text(motivo),
              onTap: () => Navigator.pop(sheet, motivo),
            ),
        ],
      ),
    ),
  );

  Future<void> _acao(String acao) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      if (acao == 'report') {
        final motivo = await _motivo();
        if (motivo == null || !mounted) return;
        await widget.service.chamar('strider_report_community', {
          'p_type': widget.tipo,
          'p_id': widget.id,
          'p_reason': motivo,
        });
        if (mounted) _aviso('Denúncia registrada para análise.');
      } else {
        final confirmou = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const TextoStrider('Bloquear corredor?'),
            content: const TextoStrider(
              'O conteúdo desse corredor ficará oculto para você.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const TextoStrider('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const TextoStrider('Bloquear'),
              ),
            ],
          ),
        );
        if (confirmou != true || !mounted) return;
        await widget.service.chamar('strider_block_user', {
          'p_target': widget.autor,
          'p_block': true,
        });
        if (!mounted) return;
        _aviso('Corredor bloqueado.');
        widget.aoBloquear?.call();
      }
    } catch (erro) {
      if (mounted) _aviso(ServicoSocial.erro(erro));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _aviso(String texto) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(texto)));

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    enabled: !_ocupado,
    tooltip: 'Opções de moderação',
    onSelected: _acao,
    itemBuilder: (_) => [
      PopupMenuItem(value: 'report', child: Text('Denunciar ${widget.rotulo}')),
      const PopupMenuItem(
        value: 'block',
        child: TextoStrider('Bloquear corredor'),
      ),
    ],
  );
}
