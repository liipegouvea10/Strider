import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../servico_feed.dart';
import '../servico_social.dart';

Future<void> compartilharPublicacao(
  BuildContext context,
  Map<String, dynamic> post,
) async {
  final box = context.findRenderObject();
  final origem = box is RenderBox
      ? box.localToGlobal(Offset.zero) & box.size
      : const Rect.fromLTWH(0, 0, 1, 1);
  try {
    await SharePlus.instance.share(
      ShareParams(
        text:
            '${post['caption'] ?? 'Publicação no Strider'}\n\nhttps://kmocmybjhlcqxwujfbsq.supabase.co/functions/v1/strider-public/invite?post=${post['id']}',
        sharePositionOrigin: origem,
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextoStrider(
            'Não foi possível compartilhar. Tente novamente.',
          ),
        ),
      );
    }
  }
}

class MenuPublicacao extends StatefulWidget {
  const MenuPublicacao({
    super.key,
    required this.post,
    required this.service,
    required this.onBloqueado,
  });
  final Map<String, dynamic> post;
  final ServicoFeed service;
  final ValueChanged<String> onBloqueado;
  @override
  State<MenuPublicacao> createState() => _MenuPublicacaoState();
}

class _MenuPublicacaoState extends State<MenuPublicacao> {
  bool busy = false;
  Future<void> acao(String action) async {
    if (busy) return;
    if (action == 'report') {
      final reason = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: TextoStrider('Por que você está denunciando?'),
              ),
              for (final r in [
                'Conteúdo inadequado',
                'Assédio ou discurso de ódio',
                'Spam ou fraude',
                'Outro',
              ])
                ListTile(title: Text(r), onTap: () => Navigator.pop(ctx, r)),
            ],
          ),
        ),
      );
      if (reason == null || !mounted) return;
      setState(() => busy = true);
      try {
        await widget.service.chamar('strider_report_post', {
          'p_post': widget.post['id'],
          'p_reason': reason,
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: TextoStrider(
                'Denúncia registrada para análise. Obrigado por avisar.',
              ),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
        }
      } finally {
        if (mounted) setState(() => busy = false);
      }
    } else {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const TextoStrider('Bloquear usuário?'),
          content: const TextoStrider(
            'As publicações e os comentários desse corredor deixarão de aparecer para você.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const TextoStrider('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const TextoStrider('Bloquear'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      setState(() => busy = true);
      try {
        await widget.service.chamar('strider_block_user', {
          'p_target': widget.post['user_id'],
          'p_block': true,
        });
        if (mounted) widget.onBloqueado(widget.post['user_id'] as String);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
        }
      } finally {
        if (mounted) setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Opções da publicação',
    enabled: !busy,
    onSelected: acao,
    itemBuilder: (_) => [
      const PopupMenuItem(
        value: 'report',
        child: TextoStrider('Denunciar publicação'),
      ),
      if (widget.post['user_id'] != widget.service.owner)
        const PopupMenuItem(
          value: 'block',
          child: TextoStrider('Bloquear usuário'),
        ),
    ],
    icon: const Icon(Icons.more_horiz, size: 20),
  );
}
