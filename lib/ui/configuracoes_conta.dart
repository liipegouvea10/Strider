import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../telas/tela_privacidade.dart';
import 'strider_ui.dart';

class ConfiguracoesConta extends StatefulWidget {
  const ConfiguracoesConta({
    super.key,
    required this.onExcluir,
    required this.conectado,
    this.onSair,
  });
  final Future<void> Function() onExcluir;
  final bool conectado;
  final VoidCallback? onSair;

  @override
  State<ConfiguracoesConta> createState() => _ConfiguracoesContaState();
}

class _ConfiguracoesContaState extends State<ConfiguracoesConta> {
  bool _confirmando = false;
  bool _excluindo = false;

  Future<void> _confirmar() async {
    if (_confirmando || _excluindo) return;
    _confirmando = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir conta permanentemente?'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tem certeza que deseja excluir sua conta? Esta ação é irreversível e todos os seus dados, moedas e histórico serão perdidos.',
            ),
            SizedBox(height: 16),
            Text(
              'Se você assinou pela App Store ou pelo Google Play, a exclusão desta conta não cancela a assinatura. Gerencie ou cancele a renovação nas configurações da loja.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('CANCELAR'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('EXCLUIR'),
          ),
        ],
      ),
    );
    _confirmando = false;
    if (!mounted || confirmed != true) return;
    setState(() => _excluindo = true);
    try {
      await widget.onExcluir();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível concluir a exclusão. Verifique sua conexão e tente novamente.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _excluindo = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Divider(height: 40, color: Colors.white12),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Text(
          'CONFIGURAÇÕES DA CONTA',
          style: TextStyle(
            color: Colors.white54,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ),
      ListTile(
        leading: const FaIcon(
          FontAwesomeIcons.shieldHalved,
          color: StriderUI.green,
          size: 22,
        ),
        title: const Text('Política de Privacidade'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const TelaPrivacidade()),
        ),
      ),
      ListTile(
        leading: _excluindo
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.redAccent,
                ),
              )
            : const FaIcon(
                FontAwesomeIcons.trashCan,
                color: Colors.redAccent,
                size: 22,
              ),
        title: Text(
          _excluindo
              ? 'Excluindo conta…'
              : 'Excluir Minha Conta Permanentemente',
          style: const TextStyle(color: Colors.redAccent),
        ),
        subtitle: widget.conectado
            ? null
            : const Text('Entre na sua conta para solicitar a exclusão.'),
        onTap: widget.conectado && !_excluindo ? _confirmar : null,
      ),
      if (widget.onSair != null)
        ListTile(
          leading: const Icon(Icons.logout),
          title: Text(widget.conectado ? 'Sair da conta' : 'Entrar na conta'),
          onTap: _excluindo ? null : widget.onSair,
        ),
    ],
  );
}
