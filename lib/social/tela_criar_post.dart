import 'package:strider/l10n/texto_strider.dart';
import 'termos_strider.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:video_compress/video_compress.dart';
import '../servico_feed.dart';
import '../servico_social.dart';
import '../ui/strider_ui.dart';
import '../ui/cores_strider.dart';
import '../ui/midias_atividade.dart';

class TelaCriarPost extends StatefulWidget {
  const TelaCriarPost({
    super.key,
    required this.service,
    required this.perfil,
    this.midiaInicial,
    this.textoInicial,
  });
  final ServicoFeed service;
  final Map<String, dynamic> perfil;
  final String? midiaInicial;
  final String? textoInicial;
  @override
  State<TelaCriarPost> createState() => _TelaCriarPostState();
}

class _TelaCriarPostState extends State<TelaCriarPost> {
  final texto = TextEditingController();
  final id = const Uuid().v4();
  final rascunhos = <String>{};
  Map<String, dynamic>? midia;
  String? erro;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    texto.text = widget.textoInicial ?? "";
    if (widget.midiaInicial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) anexar(widget.midiaInicial == 'video');
      });
    }
  }

  @override
  void dispose() {
    texto.dispose();
    unawaited(limpar());
    super.dispose();
  }

  Future<void> limpar() async {
    for (final path in rascunhos) {
      await ServicoFeed.apagarRascunhoFeed(path);
    }
  }

  Future<void> anexar(bool video) async {
    if (busy) return;
    final fonte = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const TextoStrider('Galeria'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const TextoStrider('Câmera'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (fonte == null || !mounted) return;
    setState(() {
      busy = true;
      erro = null;
    });
    File? comprimido;
    String? origem;
    try {
      widget.service.conferir();
      final picker = ImagePicker();
      final file = video
          ? await picker.pickVideo(
              source: fonte,
              maxDuration: const Duration(seconds: 15),
            )
          : await picker.pickImage(
              source: fonte,
              maxWidth: 1600,
              maxHeight: 1600,
              imageQuality: 85,
              requestFullMetadata: false,
            );
      if (file == null) return;
      origem = file.path;
      final destino = await ServicoFeed.arquivoRascunhoFeed(video: video);
      final path = destino.path;
      rascunhos.add(path);
      double? duration;
      if (video) {
        final info = await VideoCompress.getMediaInfo(file.path);
        if (info.duration == null ||
            info.duration! <= 0 ||
            info.duration! > 15000) {
          throw StateError('Escolha um vídeo de até 15 segundos.');
        }
        final result = await VideoCompress.compressVideo(
          file.path,
          quality: VideoQuality.MediumQuality,
          deleteOrigin: false,
          includeAudio: true,
          frameRate: 30,
        );
        comprimido = result?.file;
        if (comprimido == null) {
          throw StateError('Não foi possível preparar este vídeo.');
        }
        if (await comprimido.length() > 20971520) {
          throw StateError('O vídeo comprimido deve ter até 20 MB.');
        }
        duration = (result?.duration ?? info.duration!) / 1000;
        if (duration <= 0 || duration > 15) {
          throw StateError('Escolha um vídeo de até 15 segundos.');
        }
        widget.service.conferir();
        await comprimido.copy(path);
      } else {
        final bytes = await compute(prepararFoto, {
          'bytes': await file.readAsBytes(),
          'circle': false,
        });
        if (bytes.length > 5242880) {
          throw StateError('Escolha uma foto menor que 5 MB.');
        }
        widget.service.conferir();
        await destino.writeAsBytes(bytes, flush: true);
      }
      widget.service.conferir();
      if (mounted) {
        setState(
          () => midia = {
            'path': path,
            'kind': video ? 'video' : 'photo',
            if (duration != null) 'duration': duration,
          },
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => erro = e is StateError
              ? e.message.toString()
              : ServicoSocial.erro(e),
        );
      }
    } finally {
      if (comprimido != null && comprimido.path != origem) {
        try {
          await comprimido.delete();
        } catch (_) {}
      }
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> publicar() async {
    if (busy || (texto.text.trim().isEmpty && midia == null)) return;
    setState(() {
      busy = true;
      erro = null;
    });
    try {
      if (!await aceitarTermosComunidade(context, widget.service.owner) ||
          !mounted) {
        return;
      }
      final anexo = midia?['path'] as String?;
      final enviada = await widget.service.publicarComFila(id, {
        'caption': texto.text.trim(),
        if (anexo != null) 'arquivo': anexo,
        if (anexo != null) 'kind': midia?['kind'],
        if (midia?['duration'] != null) 'duration': midia?['duration'],
      });
      if (anexo != null) rascunhos.remove(anexo);
      if (mounted) {
        setState(() => busy = false);
        if (!enviada) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: TextoStrider(
                'Sua publicação foi salva neste aparelho e será enviada automaticamente assim que a conexão voltar.',
              ),
            ),
          );
        }
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) setState(() => erro = ServicoSocial.erro(e));
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Cancelar',
          onPressed: busy ? null : () => Navigator.pop(context),
          icon: const Icon(Icons.close),
        ),
        title: const TextoStrider('Criar publicação'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ListenableBuilder(
              listenable: texto,
              builder: (_, __) => FilledButton(
                onPressed: busy || (texto.text.trim().isEmpty && midia == null)
                    ? null
                    : publicar,
                style: FilledButton.styleFrom(
                  backgroundColor: verdeStrider,
                  foregroundColor: Colors.black,
                  disabledBackgroundColor: StriderUI.surface,
                  disabledForegroundColor: Colors.white60,
                  minimumSize: const Size(88, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                child: const TextoStrider('Publicar'),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (busy) const LinearProgressIndicator(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        StriderAvatar(
                          avatar: widget.perfil['avatar'] ?? '🏃',
                          frameId: widget.perfil['frame'],
                          prestigio: widget.perfil['prestige'] ?? 0,
                          radius: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            widget.perfil['name'] ?? 'Corredor',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: texto,
                      autofocus: widget.midiaInicial == null,
                      enabled: !busy,
                      maxLength: 3000,
                      minLines: 7,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      decoration: const InputDecoration(
                        hint: TextoStrider(
                          'Escreva algo ou compartilhe um treino...',
                        ),
                        border: InputBorder.none,
                        filled: false,
                      ),
                    ),
                    if (midia != null) ...[
                      MidiasAtividade(media: [midia], bucket: 'strider-social'),
                      TextButton.icon(
                        onPressed: busy
                            ? null
                            : () => setState(() => midia = null),
                        icon: const Icon(Icons.close),
                        label: const TextoStrider('Remover anexo'),
                      ),
                    ],
                    if (erro != null)
                      Text(
                        erro!,
                        style: const TextStyle(color: StriderUI.emphasis),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: busy ? null : () => anexar(false),
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: const TextoStrider('Foto'),
                  ),
                  TextButton.icon(
                    onPressed: busy ? null : () => anexar(true),
                    icon: const Icon(Icons.videocam_outlined),
                    label: const TextoStrider('Vídeo • até 15 s'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
