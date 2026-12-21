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
      const PreferenciaCoachVoz(compacta: true),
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
          borderColor: Colors.transparent,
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
        child: leading ?? Icon(icone, color: StriderUI.activeText, size: 23),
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

class ConviteProStrider extends StatelessWidget {
  const ConviteProStrider({
    super.key,
    required this.nome,
    required this.temPlanilhas,
    required this.onAbrir,
  }) : _molduras = false,
       onPlanos = null;

  const ConviteProStrider.molduras({
    super.key,
    required this.nome,
    required this.onAbrir,
    required this.onPlanos,
  }) : _molduras = true,
       temPlanilhas = false;

  final String nome;
  final bool temPlanilhas, _molduras;
  final VoidCallback onAbrir;
  final VoidCallback? onPlanos;

  @override
  Widget build(BuildContext context) {
    final primeiroNome = nome.trim().split(RegExp(r'\s+')).first;
    final titulo = mensagemStrider(
      context,
      _molduras
          ? (primeiroNome.isEmpty
                ? 'Explore as molduras exclusivas'
                : '{name}, explore as molduras exclusivas')
          : (primeiroNome.isEmpty
                ? 'Seja Strider PRO'
                : '{name}, seja Strider PRO'),
      {'name': primeiroNome},
    );
    const corBotao = Color(0xFF55E59B);
    const corTextoBotao = Color(0xFF092116);
    const estiloBeneficios = TextStyle(
      color: Color(0xFFD6EBDF),
      fontSize: 12,
      height: 1.45,
    );
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(21),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0, .62, 1],
          colors: [Color(0xFF154E37), Color(0xFF10281E), Color(0xFF191A14)],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(17, 17, 14, 15),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    height: 1.18,
                  ),
                ),
                const SizedBox(height: 7),
                if (!_molduras) ...[
                  const TextoStrider(
                    'Mais duelos e molduras exclusivas.',
                    style: estiloBeneficios,
                  ),
                  if (!temPlanilhas)
                    const TextoStrider(
                      'Planilhas Strider no PRO 2.',
                      style: estiloBeneficios,
                    ),
                ],
                const SizedBox(height: 13),
                FilledButton(
                  onPressed: onAbrir,
                  style:
                      FilledButton.styleFrom(
                        backgroundColor: corBotao,
                        foregroundColor: corTextoBotao,
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: StriderUI.font,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ).copyWith(
                        backgroundBuilder: (context, states, child) =>
                            child ?? const SizedBox.shrink(),
                      ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: TextoStrider(
                          _molduras ? 'Ver molduras' : 'Ver planos',
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_rounded, size: 15),
                    ],
                  ),
                ),
                if (onPlanos != null)
                  TextButton(
                    onPressed: onPlanos,
                    style: TextButton.styleFrom(
                      foregroundColor: corBotao,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const TextoStrider('Ver planos PRO'),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: _molduras ? 50 : 69,
            height: _molduras ? 58 : 80,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0x26FFDA87), Color(0x00FFDA87)],
                ),
              ),
              child: Center(
                child: CustomPaint(
                  size: _molduras ? const Size(34, 27) : const Size(49, 38),
                  painter: const _CoroaPro(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoroaPro extends CustomPainter {
  const _CoroaPro();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 52, size.height / 40);
    final contorno = Paint()
      ..color = const Color(0xFFFFD487)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final coroa = Path()
      ..moveTo(6, 11)
      ..lineTo(16, 21)
      ..lineTo(26, 6)
      ..lineTo(36, 21)
      ..lineTo(46, 11)
      ..lineTo(41, 31)
      ..quadraticBezierTo(40, 34, 37, 34)
      ..lineTo(15, 34)
      ..quadraticBezierTo(12, 34, 11, 31)
      ..close();
    canvas.drawPath(coroa, contorno);
    canvas.drawLine(const Offset(15, 28), const Offset(37, 28), contorno);
    final ponto = Paint()..color = const Color(0xFFFFE0A2);
    for (final coord in const [Offset(6, 10), Offset(26, 5), Offset(46, 10)]) {
      canvas.drawCircle(coord, 2.8, ponto);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CoroaPro oldDelegate) => false;
}

class SeloProMinhaConta extends StatelessWidget {
  const SeloProMinhaConta({super.key, required this.plano});
  final String plano;

  @override
  Widget build(BuildContext context) => Semantics(
    label: mensagemStrider(context, 'Plano {plan} ativo', {'plan': plano}),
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
            CustomPaint(size: Size(15, 12), painter: _CoroaPro()),
            SizedBox(width: 4),
            Text(
              'PRO',
              style: TextStyle(
                fontFamily: StriderUI.font,
                letterSpacing: .6,
                color: verdeStrider,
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
