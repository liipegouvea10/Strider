import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../l10n/texto_strider.dart';
import 'midias_atividade.dart';
import 'strider_ui.dart';

class GaleriaCorrida extends StatefulWidget {
  const GaleriaCorrida({
    super.key,
    required this.arquivos,
    required this.paginaInicial,
    required this.percurso,
    this.miniaturaRota,
    required this.detalhes,
  });
  final int paginaInicial;
  final List<({Map anexo, String bucket})> arquivos;
  final Widget? percurso, miniaturaRota;
  final List<Widget> detalhes;

  @override
  State<GaleriaCorrida> createState() => _GaleriaCorridaState();
}

class _GaleriaCorridaState extends State<GaleriaCorrida> {
  final painel = DraggableScrollableController();
  late final paginas = PageController(initialPage: widget.paginaInicial);
  static const inicial = .52;
  late int pagina = widget.paginaInicial;

  @override
  void dispose() {
    painel.dispose();
    paginas.dispose();
    super.dispose();
  }

  double get fracao => painel.isAttached ? painel.size : inicial;

  void moverPainel(double destino) {
    if (MediaQuery.disableAnimationsOf(context)) {
      painel.jumpTo(destino);
    } else {
      painel.animateTo(
        destino,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    }
  }

  Widget midia(int indice, {bool miniatura = false, VoidCallback? ampliar}) {
    if (indice == widget.arquivos.length) {
      return miniatura
          ? widget.miniaturaRota ?? const Icon(Icons.route_rounded)
          : Padding(
              padding: EdgeInsets.only(
                top: MediaQuery.paddingOf(context).top,
                bottom: 60,
              ),
              child: widget.percurso!,
            );
    }
    final arquivo = widget.arquivos[indice];
    if (miniatura && arquivo.anexo['kind'] == 'video') {
      return const Icon(Icons.play_circle_outline);
    }
    return MidiasAtividade(
      media: [arquivo.anexo],
      bucket: arquivo.bucket,
      pagina: true,
      ajuste: !miniatura && fracao <= .25 ? BoxFit.contain : BoxFit.cover,
      onAbrir: ampliar,
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.arquivos.length + (widget.percurso == null ? 0 : 1);
    return LayoutBuilder(
      builder: (context, box) {
        final minimo =
            ((52 + MediaQuery.paddingOf(context).bottom) / box.maxHeight).clamp(
              .08,
              .25,
            );
        final topo = MediaQuery.paddingOf(context).top;
        final maximo = (1 - topo / box.maxHeight).clamp(.56, 1.0);
        return Stack(
          children: [
            AnimatedBuilder(
              animation: painel,
              builder: (context, _) {
                final altura = (1 - fracao) * box.maxHeight;
                return SizedBox(
                  height: altura,
                  width: double.infinity,
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.topCenter,
                      minHeight: math.max(altura, 240 + topo),
                      maxHeight: math.max(altura, 240 + topo),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          PageView.builder(
                            controller: paginas,
                            itemCount: total,
                            onPageChanged: (i) => setState(() => pagina = i),
                            itemBuilder: (_, i) => midia(
                              i,
                              ampliar: () =>
                                  moverPainel(fracao <= .25 ? inicial : minimo),
                            ),
                          ),
                          if (total > 1 && altura >= topo + 70)
                            Positioned(
                              left: 12,
                              bottom: 8 + math.max(0.0, 240 + topo - altura),
                              right: 12,
                              child: SizedBox(
                                height: 46,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: total,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 6),
                                  itemBuilder: (_, i) {
                                    final label = i == widget.arquivos.length
                                        ? 'Percurso'
                                        : widget.arquivos[i].anexo['kind'] ==
                                              'video'
                                        ? 'Vídeo'
                                        : 'Foto';
                                    return Semantics(
                                      button: true,
                                      selected: pagina == i,
                                      label:
                                          '${mensagemStrider(context, label)} · ${i + 1}/$total',
                                      child: GestureDetector(
                                        key: ValueKey('miniatura-$i'),
                                        onTap: () => paginas.jumpToPage(i),
                                        child: Container(
                                          width: 54,
                                          padding: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            color: Colors.black87,
                                            borderRadius: BorderRadius.circular(
                                              11,
                                            ),
                                            border: Border.all(
                                              color: pagina == i
                                                  ? StriderUI.primary
                                                  : Colors.white54,
                                              width: 2,
                                            ),
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              7,
                                            ),
                                            child: ExcludeSemantics(
                                              child: IgnorePointer(
                                                child: midia(
                                                  i,
                                                  miniatura: true,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            DraggableScrollableSheet(
              controller: painel,
              initialChildSize: inicial,
              minChildSize: minimo,
              maxChildSize: maximo,
              snap: true,
              snapSizes: const [inicial],
              builder: (context, scroll) => Material(
                color: StriderUI.bg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(22),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListView(
                  controller: scroll,
                  primary: false,
                  padding: EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    28 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    Semantics(
                      button: true,
                      label: mensagemStrider(context, 'Estatísticas'),
                      child: GestureDetector(
                        key: const ValueKey('puxador-atividade'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => moverPainel(
                          fracao >= maximo - .02 ? minimo : maximo,
                        ),
                        child: SizedBox(
                          height: 44,
                          child: Center(
                            child: Container(
                              width: 44,
                              height: 4,
                              decoration: BoxDecoration(
                                color: Colors.white54,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    ...widget.detalhes,
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
