import 'package:strider/l10n/texto_strider.dart';
import '../social/termos_strider.dart';
import '../voz/controle_voz.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../telas/tela_privacidade.dart';
import '../social/contas_bloqueadas.dart';
import 'strider_ui.dart';
import 'minha_conta.dart';

class ConfiguracoesConta extends StatefulWidget {
  const ConfiguracoesConta({
    super.key,
    required this.onExcluir,
    required this.conectado,
    this.onSair,
    this.compacto = false,
  });
  final Future<void> Function() onExcluir;
  final bool conectado;
  final bool compacto;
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
        title: const TextoStrider('Excluir conta permanentemente?'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextoStrider(
              'Tem certeza que deseja excluir sua conta? Esta ação é irreversível e todos os seus dados, moedas e histórico serão perdidos.',
            ),
            SizedBox(height: 16),
            TextoStrider(
              'Se você assinou pela App Store ou pelo Google Play, a exclusão desta conta não cancela a assinatura. Gerencie ou cancele a renovação nas configurações da loja.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const TextoStrider('CANCELAR'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const TextoStrider('EXCLUIR'),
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
            content: TextoStrider(
              'Não foi possível concluir a exclusão. Verifique sua conexão e tente novamente.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _excluindo = false);
    }
  }

  Widget _listaCompacta(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GrupoMinhaConta(
        titulo: 'SUA CONTA',
        children: [
          const PreferenciaCoachVoz(),
          if (widget.conectado)
            ItemMinhaConta(
              titulo: 'Contas bloqueadas',
              icone: Icons.block_outlined,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const ContasBloqueadas(),
                ),
              ),
            ),
        ],
      ),
      GrupoMinhaConta(
        titulo: 'SOBRE O STRIDER',
        children: [
          ItemMinhaConta(
            titulo: 'Termos e condições',
            icone: Icons.description_outlined,
            onTap: () => abrirPaginaLegal(context, 'termos'),
          ),
          ItemMinhaConta(
            titulo: 'Política de Privacidade',
            icone: Icons.privacy_tip_outlined,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const TelaPrivacidade()),
            ),
          ),
          ItemMinhaConta(
            titulo: 'Solicitar exclusão pelo site',
            icone: Icons.open_in_new,
            onTap: () => abrirPaginaLegal(context, 'excluir-conta'),
          ),
        ],
      ),
      const SizedBox(height: 24),
      PremiumCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          leading: _excluindo
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.delete_outline),
          title: TextoStrider(
            _excluindo ? 'Excluindo conta…' : 'Excluir conta',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: widget.conectado && !_excluindo ? _confirmar : null,
        ),
      ),
      const SizedBox(height: 24),
      if (widget.onSair != null)
        FilledButton.icon(
          onPressed: _excluindo ? null : widget.onSair,
          icon: const Icon(Icons.logout),
          label: TextoStrider(
            widget.conectado ? 'Sair da conta' : 'Entrar na conta',
          ),
        ),
      const SizedBox(height: 24),
      const TextoStrider(
        'Strider',
        textAlign: TextAlign.center,
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => widget.compacto
      ? _listaCompacta(context)
      : Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            const PremiumCard(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: PreferenciaCoachVoz(),
            ),
            const SizedBox(height: 12),
            if (widget.conectado) ...[
              PremiumCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: ListTile(
                  leading: const BadgeRelevo(child: Icon(Icons.block_outlined)),
                  title: const TextoStrider('Contas bloqueadas'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const ContasBloqueadas(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextoStrider(
                'CONFIGURAÇÕES DA CONTA',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            PremiumCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: ListTile(
                leading: const BadgeRelevo(
                  child: FaIcon(
                    FontAwesomeIcons.shieldHalved,
                    color: StriderUI.primary,
                    size: 22,
                  ),
                ),
                title: const TextoStrider('Política de Privacidade'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const TelaPrivacidade(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              title: const TextoStrider('Termos de Uso da Comunidade'),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => abrirPaginaLegal(context, 'termos'),
            ),
            ListTile(
              title: const TextoStrider('Solicitar exclusão pelo site'),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => abrirPaginaLegal(context, 'excluir-conta'),
            ),
            PremiumCard(
              accent: Colors.redAccent,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: ListTile(
                leading: BadgeRelevo(
                  color: Colors.redAccent,
                  child: _excluindo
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
                ),
                title: TextoStrider(
                  _excluindo
                      ? 'Excluindo conta…'
                      : 'Excluir Minha Conta Permanentemente',
                  style: const TextStyle(color: Colors.redAccent),
                ),
                subtitle: widget.conectado
                    ? null
                    : const TextoStrider(
                        'Entre na sua conta para solicitar a exclusão.',
                      ),
                onTap: widget.conectado && !_excluindo ? _confirmar : null,
              ),
            ),
            const SizedBox(height: 12),
            if (widget.onSair != null)
              PremiumCard(
                accent: StriderUI.emphasis,
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: ListTile(
                  leading: const BadgeRelevo(
                    color: StriderUI.emphasis,
                    child: Icon(Icons.logout, color: StriderUI.emphasis),
                  ),
                  title: TextoStrider(
                    widget.conectado ? 'Sair da conta' : 'Entrar na conta',
                  ),
                  onTap: _excluindo ? null : widget.onSair,
                ),
              ),
          ],
        );
}
