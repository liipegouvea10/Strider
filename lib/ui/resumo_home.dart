import 'package:strider/l10n/texto_strider.dart';
import 'feedback_strider.dart';
import 'painel_patente.dart';
import 'package:flutter/material.dart';
import '../modelos/progressao_corrida.dart';
import 'strider_ui.dart';

/// Resumo visual da Home. Os cálculos da semana e as ações continuam no Dashboard.
class ResumoHome extends StatelessWidget {
  const ResumoHome({
    super.key,
    required this.nome,
    required this.avatar,
    required this.moldura,
    required this.progressao,
    required this.kmSemana,
    required this.corridasSemana,
    required this.paceSemana,
    required this.tempoSemana,
    required this.onEditar,
    required this.onLoja,
    required this.estante,
    required this.onConquistas,
    required this.onClas,
    required this.resumoConquistas,
    this.onSemana,
    this.mostrarIdentidade = true,
  });
  final bool mostrarIdentidade;
  final VoidCallback? onSemana;
  final Widget Function(Widget Function(VoidCallback onTap) builder) estante;
  final String resumoConquistas;
  final String nome, avatar, paceSemana, tempoSemana;
  final String? moldura;
  final ProgressaoCorrida progressao;
  final double kmSemana;
  final int corridasSemana;
  final VoidCallback onEditar, onLoja, onConquistas, onClas;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final progressoTexto = rotuloProgressoPatente(context, progressao);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mostrarIdentidade)
          Row(
            children: [
              Tooltip(
                message: 'Editar perfil',
                child: Semantics(
                  label: 'Editar perfil',
                  button: true,
                  child: InkWell(
                    onTap: onEditar,
                    customBorder: const CircleBorder(),
                    child: StriderAvatar(
                      avatar: avatar,
                      radius: 30,
                      frameId: moldura,
                      frame: StriderUI.corMoldura(moldura),
                      prestigio: progressao.prestigio,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nome,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: StriderUI.font,
                        fontFeatures: [FontFeature.tabularFigures()],
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      mensagemStrider(context, progressao.patente),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: StriderUI.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      progressoTexto,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Tooltip(
                      message: progressoTexto,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: ProgressoRelevo(
                          value: progressao.progresso,
                          height: 7,
                          label: progressoTexto,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        if (mostrarIdentidade) const SizedBox(height: 24),
        ToqueStrider(
          onTap: onSemana,
          radius: 20,
          child: _CardHome(
            corredor: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (onSemana != null)
                  const Align(
                    alignment: Alignment.centerRight,
                    child: Icon(Icons.chevron_right, size: 18),
                  ),
                TextoStrider(
                  'SUA SEMANA',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          kmSemana.toStringAsFixed(1),
                          style: StriderUI.number.copyWith(fontSize: 48),
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 8, bottom: 7),
                      child: Text('km', style: TextStyle(fontSize: 17)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _MetricaHome(
                        valor: '$corridasSemana',
                        titulo: 'Corridas',
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _MetricaHome(
                        valor: paceSemana,
                        titulo: 'Pace médio',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  mensagemStrider(context, '{time} em movimento', {
                    'time': tempoSemana,
                  }),
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, box) {
            const espaco = 12.0;
            final largura = (box.maxWidth - espaco) / 2;
            final escala = MediaQuery.textScalerOf(context);
            final altura =
                largura.clamp(124.0, 160.0).toDouble() +
                (escala.scale(18) - 18).clamp(0.0, double.infinity);
            return Column(
              children: [
                _LinhaAtalhosHome(
                  esquerda: _AtalhoHome(
                    icone: Icons.shopping_bag_outlined,
                    titulo: 'Loja Strider',
                    subtitulo: 'Molduras e planos',
                    cor: StriderUI.emphasis,
                    altura: altura,
                    onTap: onLoja,
                  ),
                  direita: estante(
                    (onTap) => _AtalhoHome(
                      icone: Icons.emoji_events_outlined,
                      titulo: 'Estante de Troféus',
                      subtitulo: 'Ver coleção',
                      cor: StriderUI.primary,
                      altura: altura,
                      onTap: onTap,
                    ),
                  ),
                ),
                const SizedBox(height: espaco),
                _LinhaAtalhosHome(
                  esquerda: _AtalhoHome(
                    icone: Icons.workspace_premium_outlined,
                    titulo: 'Suas Conquistas',
                    subtitulo: resumoConquistas,
                    cor: StriderUI.emphasis,
                    altura: altura,
                    onTap: onConquistas,
                  ),
                  direita: _AtalhoHome(
                    icone: Icons.shield_outlined,
                    titulo: 'Clãs',
                    subtitulo: 'Ver meus clãs',
                    cor: StriderUI.primary,
                    altura: altura,
                    onTap: onClas,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _MetricaHome extends StatelessWidget {
  const _MetricaHome({required this.valor, required this.titulo});
  final String valor, titulo;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          valor,
          style: StriderUI.number.copyWith(
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      TextoStrider(
        titulo,
        style: TextStyle(
          fontSize: 11,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ],
  );
}

class _LinhaAtalhosHome extends StatelessWidget {
  const _LinhaAtalhosHome({required this.esquerda, required this.direita});

  final Widget esquerda, direita;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: esquerda),
        const SizedBox(width: 12),
        Expanded(child: direita),
      ],
    ),
  );
}

class _AtalhoHome extends StatelessWidget {
  const _AtalhoHome({
    required this.icone,
    required this.titulo,
    required this.subtitulo,
    required this.cor,
    required this.altura,
    required this.onTap,
  });

  final IconData icone;
  final String titulo, subtitulo;
  final Color cor;
  final double altura;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _CardHome(
    padding: EdgeInsets.zero,
    accent: cor,
    child: ToqueStrider(
      onTap: onTap,
      radius: 20,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: altura),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icone, color: Colors.white, size: 25),
              const SizedBox(height: 6),
              TextoStrider(
                titulo,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: StriderUI.font,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                mensagemStrider(context, subtitulo),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CardHome extends StatelessWidget {
  const _CardHome({
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.accent = StriderUI.primary,
    this.corredor = false,
  });
  final Color accent;
  final Widget child;
  final EdgeInsets padding;
  final bool corredor;
  @override
  Widget build(BuildContext context) => Material(
    clipBehavior: Clip.antiAlias,
    color: StriderUI.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(
        color: Color.lerp(StriderUI.divider, accent, .015)!,
        width: 1,
      ),
    ),
    child: Ink(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: StriderUI.cardGradient,
      ),
      child: Padding(
        padding: padding,
        child: corredor ? MarcaDaguaCorredor(child: child) : child,
      ),
    ),
  );
}
