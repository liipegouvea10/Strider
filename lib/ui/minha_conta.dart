import 'cores_strider.dart';
import 'feedback_strider.dart' show reduzirAnimacoes;
import 'package:flutter/material.dart';
import '../l10n/texto_strider.dart';
import '../servico_permissoes_corrida.dart';
import '../social/tela_notificacoes.dart';
import '../voz/controle_voz.dart';
import 'seletor_idioma.dart';
import 'strider_ui.dart';

class PreferenciasMinhaConta extends StatelessWidget {
  const PreferenciasMinhaConta({
    super.key,
    required this.conectado,
    this.onNotificacoes,
    this.onDadosFisicos,
  });

  final bool conectado;
  final VoidCallback? onNotificacoes, onDadosFisicos;

  Future<void> _abrirPermissoes(BuildContext context) async {
    try {
      await PermissoesCorrida().abrirConfiguracoes();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextoStrider('Abra os ajustes do Strider no aparelho.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => GrupoMinhaConta(
    titulo: 'MINHAS PREFERÊNCIAS',
    children: [
      if (conectado)
        const PreferenciaNotificacoes(
          contentPadding: EdgeInsets.symmetric(horizontal: 16),
        ),
      if (conectado && onNotificacoes != null)
        ItemMinhaConta(
          titulo: 'Central de notificações',
          icone: Icons.inbox_outlined,
          onTap: onNotificacoes,
        ),
      ItemMinhaConta(
        titulo: 'Permissões do aplicativo',
        icone: Icons.admin_panel_settings_outlined,
        onTap: () => _abrirPermissoes(context),
      ),
      const AcessoIdioma(semCartao: true),
      const PreferenciaCoachVoz(),
      if (conectado && onDadosFisicos != null)
        ItemMinhaConta(
          titulo: 'Meus dados físicos',
          icone: Icons.monitor_weight_outlined,
          onTap: onDadosFisicos,
        ),
    ],
  );
}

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

class ConviteProMinhaConta extends StatelessWidget {
  const ConviteProMinhaConta({
    super.key,
    required this.temPlanilhas,
    required this.onAbrir,
  });
  final bool temPlanilhas;
  final VoidCallback onAbrir;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18),
    child: PremiumCard(
      accent: verdeStrider,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.workspace_premium_outlined,
                color: verdeStrider,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextoStrider(
                  'Conheça o Strider Pro',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextoStrider(
            temPlanilhas
                ? 'Tenha mais duelos por semana e acesso à Liga PRO.'
                : 'Tenha mais duelos por semana. As Planilhas Strider estão incluídas no Pro 2.',
          ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: verdeStrider,
              foregroundColor: Colors.black,
            ),
            onPressed: onAbrir,
            child: const TextoStrider('Ver planos Pro'),
          ),
        ],
      ),
    ),
  );
}

class SeloProMinhaConta extends StatelessWidget {
  const SeloProMinhaConta({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: mensagemStrider(context, 'Assinante Strider Pro'),
    excludeSemantics: true,
    child: TweenAnimationBuilder<double>(
      duration: reduzirAnimacoes(context)
          ? Duration.zero
          : const Duration(milliseconds: 480),
      tween: Tween(begin: .7, end: 0),
      builder: (context, brilho, child) => DecoratedBox(
        decoration: BoxDecoration(
          color: StriderUI.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: verdeStrider),
          boxShadow: [
            BoxShadow(
              color: verdeStrider.withValues(alpha: brilho),
              blurRadius: 12,
            ),
          ],
        ),
        child: child,
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.workspace_premium_outlined,
              color: verdeStrider,
              size: 13,
            ),
            SizedBox(width: 3),
            Text(
              'PRO',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
