import 'package:strider/l10n/texto_strider.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import '../ui/strider_ui.dart';
import 'cartao_atividade.dart';
import 'dados_compartilhamento.dart';
import 'exportacao_atividade.dart';

const _fundo = StriderUI.bg;
const _realce = Color(0xFFBEBEBE);

class TelaCompartilharAtividade extends StatefulWidget {
  const TelaCompartilharAtividade({super.key, required this.atividade});
  final Map<String, dynamic> atividade;
  @override
  State<TelaCompartilharAtividade> createState() =>
      _TelaCompartilharAtividadeState();
}

class _TelaCompartilharAtividadeState extends State<TelaCompartilharAtividade> {
  late final dados = DadosCompartilhamento(widget.atividade);
  final controller = PageController(viewportFraction: .78);
  final keys = List.generate(4, (_) => GlobalKey());
  int modelo = 0;
  bool ocupado = false, carregandoMapa = false;
  Uint8List? mapa;
  String? erroMapa;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void mensagem(String texto) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(texto)));
    }
  }

  Future<void> carregarMapa() async {
    if (carregandoMapa || mapa != null) return;
    setState(() {
      carregandoMapa = true;
      erroMapa = null;
    });
    try {
      final bytes = await ExportacaoAtividade.mapa(dados);
      if (!mounted) return;
      await precacheImage(MemoryImage(bytes), context);
      if (mounted) setState(() => mapa = bytes);
    } catch (_) {
      if (mounted) {
        setState(
          () => erroMapa = dados.coordenadas.length < 2
              ? 'Sem coordenadas GPS. Os adesivos continuam disponíveis.'
              : 'Não foi possível carregar o mapa. Verifique a conexão e tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => carregandoMapa = false);
    }
  }

  Future<void> agir(int acao, Rect origem) async {
    if (ocupado || (modelo == 2 && mapa == null)) return;
    setState(() => ocupado = true);
    try {
      final bytes = await ExportacaoAtividade.capturar(keys[modelo]);
      if (!mounted) return;
      if (acao == 2) {
        final fonte = await showModalBottomSheet<ImageSource>(
          context: context,
          builder: (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const TextoStrider('Escolher da galeria'),
                  onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                ),
                ListTile(
                  leading: const Icon(Icons.camera_alt_outlined),
                  title: const TextoStrider('Tirar foto'),
                  onTap: () => Navigator.pop(ctx, ImageSource.camera),
                ),
              ],
            ),
          ),
        );
        if (fonte == null || !mounted) return;
        final photo = await ImagePicker().pickImage(
          source: fonte,
          maxWidth: 2400,
          maxHeight: 3200,
          imageQuality: 95,
          requestFullMetadata: false,
        );
        if (photo == null || !mounted) return;
        await precacheImage(FileImage(File(photo.path)), context);
        if (!mounted) return;
        await precacheImage(MemoryImage(bytes), context);
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) =>
                MontagemAtividade(foto: File(photo.path), adesivo: bytes),
          ),
        );
      } else {
        await ExportacaoAtividade.executar(acao, bytes, origem);
        if (acao == 0) mensagem('Adesivo copiado! Cole sobre sua foto');
        if (acao == 1) mensagem('Imagem salva na galeria');
      }
    } on GalException catch (e) {
      mensagem(
        e.type == GalExceptionType.permissionDenied
            ? 'Permita salvar fotos nas configurações do aparelho.'
            : 'Não foi possível salvar a imagem na galeria.',
      );
    } catch (_) {
      mensagem(
        'Não foi possível concluir. Verifique as permissões e tente novamente.',
      );
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _fundo,
    body: SafeArea(
      child: Column(
        children: [
          _Cabecalho(onClose: ocupado ? null : () => Navigator.pop(context)),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final altura = (constraints.maxHeight - 40).clamp(120.0, 640.0);
                return Center(
                  child: SizedBox(
                    height: altura,
                    child: PageView.builder(
                      controller: controller,
                      physics: ocupado
                          ? const NeverScrollableScrollPhysics()
                          : null,
                      itemCount: 4,
                      onPageChanged: (i) {
                        setState(() => modelo = i);
                        if (i == 2) {
                          carregarMapa();
                        }
                      },
                      itemBuilder: (context, i) => Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: 360 / 640,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(25),
                                border: Border.all(
                                  color: modelo == i
                                      ? StriderUI.activeText
                                      : StriderUI.outline,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(21),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (i != 2)
                                      const CustomPaint(
                                        painter: XadrezTransparencia(),
                                      ),
                                    FittedBox(
                                      fit: BoxFit.contain,
                                      child: RepaintBoundary(
                                        key: keys[i],
                                        child: CartaoAtividade(
                                          dados: dados,
                                          modelo: i,
                                          mapa: mapa,
                                        ),
                                      ),
                                    ),
                                    if (i == modelo)
                                      const Positioned(
                                        top: 10,
                                        right: 10,
                                        child: CircleAvatar(
                                          radius: 14,
                                          backgroundColor: StriderUI.activeText,
                                          child: Icon(
                                            Icons.check_rounded,
                                            color: _fundo,
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                    if (i == 2 && carregandoMapa)
                                      const Center(
                                        child: CircularProgressIndicator(
                                          color: _realce,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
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
          if (modelo == 2 && erroMapa != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      erroMapa!,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tentar carregar mapa',
                    onPressed: carregarMapa,
                    icon: const Icon(Icons.refresh, color: _realce),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                4,
                (i) => Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: i == modelo ? 20 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == modelo ? StriderUI.activeText : Colors.white24,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
            ),
          ),
          AcoesCompartilhamento(
            ocupado: ocupado,
            habilitado: modelo != 2 || mapa != null,
            onTap: agir,
          ),
        ],
      ),
    ),
  );
}

class _Cabecalho extends StatelessWidget {
  const _Cabecalho({required this.onClose});
  final VoidCallback? onClose;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
    child: Row(
      children: [
        IconButton.filledTonal(
          onPressed: onClose,
          tooltip: 'Fechar',
          icon: const Icon(Icons.close),
          style: IconButton.styleFrom(
            backgroundColor: StriderUI.surfaceRaised,
            foregroundColor: Colors.white,
          ),
        ),
        const SizedBox(width: 16),
        const Expanded(
          child: TextoStrider(
            'COMPARTILHAR ATIVIDADE',
            maxLines: 2,
            style: TextStyle(
              fontFamily: 'BarlowCondensed',
              fontFeatures: [FontFeature.tabularFigures()],
              color: Colors.white70,
              fontWeight: FontWeight.w700,
              fontSize: 20,
              letterSpacing: 1,
            ),
          ),
        ),
      ],
    ),
  );
}

class AcoesCompartilhamento extends StatelessWidget {
  const AcoesCompartilhamento({
    super.key,
    required this.ocupado,
    required this.onTap,
    this.habilitado = true,
    this.sobreFoto = true,
  });
  final bool ocupado, habilitado, sobreFoto;
  final void Function(int, Rect) onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 12, 8, 20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (ocupado)
          const LinearProgressIndicator(
            minHeight: 2,
            color: _realce,
            backgroundColor: Colors.transparent,
          ),
        Row(
          children: [
            for (final a in [
              (Icons.copy_outlined, 'Copiar', 0),
              (Icons.download_rounded, 'Salvar', 1),
              if (sobreFoto)
                (Icons.add_photo_alternate_outlined, 'Sobre Foto', 2),
              (Icons.ios_share_rounded, 'Compartilhar', 3),
            ])
              Expanded(
                child: Builder(
                  builder: (ctx) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              StriderUI.surfaceRaised,
                              StriderUI.surface,
                            ],
                          ),
                          border: Border.all(color: Colors.white24),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black54,
                              offset: Offset(0, 4),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: IconButton(
                          onPressed: ocupado || !habilitado
                              ? null
                              : () {
                                  final box =
                                      ctx.findRenderObject()! as RenderBox;
                                  onTap(
                                    a.$3,
                                    box.localToGlobal(Offset.zero) & box.size,
                                  );
                                },
                          tooltip: a.$2,
                          icon: Icon(a.$1),
                          iconSize: 28,
                          color: Colors.white,
                          disabledColor: Colors.white24,
                          padding: const EdgeInsets.all(14),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        a.$2,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class MontagemAtividade extends StatefulWidget {
  const MontagemAtividade({
    super.key,
    required this.foto,
    required this.adesivo,
  });
  final File foto;
  final Uint8List adesivo;
  @override
  State<MontagemAtividade> createState() => _MontagemAtividadeState();
}

class _MontagemAtividadeState extends State<MontagemAtividade> {
  final keyArte = GlobalKey();
  Offset posicao = Offset.zero, inicio = Offset.zero, foco = Offset.zero;
  double escala = .68, escalaInicial = .68;
  bool ocupado = false;
  Future<void> agir(int acao, Rect origem) async {
    setState(() => ocupado = true);
    try {
      final bytes = await ExportacaoAtividade.capturar(keyArte);
      await ExportacaoAtividade.executar(acao, bytes, origem);
      if (mounted && acao != 3) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              acao == 0
                  ? 'Adesivo copiado! Cole sobre sua foto'
                  : 'Imagem salva na galeria',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: TextoStrider(
              'Não foi possível exportar. Confira as permissões do aparelho.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _fundo,
    body: SafeArea(
      child: Column(
        children: [
          _Cabecalho(onClose: ocupado ? null : () => Navigator.pop(context)),
          const TextoStrider(
            'Arraste e use dois dedos para ajustar',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (ctx, c) {
                final largura = (c.maxHeight * 9 / 16).clamp(0.0, c.maxWidth);
                final fator = largura / 360;
                return Center(
                  child: SizedBox(
                    width: largura,
                    height: largura * 16 / 9,
                    child: GestureDetector(
                      onScaleStart: ocupado
                          ? null
                          : (d) {
                              inicio = posicao;
                              foco = d.localFocalPoint;
                              escalaInicial = escala;
                            },
                      onScaleUpdate: ocupado
                          ? null
                          : (d) => setState(() {
                              posicao =
                                  inicio + (d.localFocalPoint - foco) / fator;
                              posicao = Offset(
                                posicao.dx.clamp(-280, 280),
                                posicao.dy.clamp(-520, 520),
                              );
                              escala = (escalaInicial * d.scale).clamp(.2, 1.8);
                            }),
                      child: FittedBox(
                        child: RepaintBoundary(
                          key: keyArte,
                          child: SizedBox(
                            width: 360,
                            height: 640,
                            child: ClipRect(
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.file(widget.foto, fit: BoxFit.cover),
                                  Transform.translate(
                                    offset: posicao,
                                    child: Transform.scale(
                                      scale: escala,
                                      child: Image.memory(
                                        widget.adesivo,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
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
          AcoesCompartilhamento(
            ocupado: ocupado,
            sobreFoto: false,
            onTap: agir,
          ),
        ],
      ),
    ),
  );
}
