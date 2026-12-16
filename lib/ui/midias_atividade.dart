import 'package:strider/l10n/texto_strider.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

/// Signed URLs are short-lived and storage checks activity visibility on issuance.
class MidiasAtividade extends StatefulWidget {
  const MidiasAtividade({
    super.key,
    required this.media,
    this.bucket = 'strider-activities',
    this.expandida = false,
    this.onAbrir,
    this.onAbrirAnexo,
    this.compacta = false,
    this.pagina = false,
    this.ajuste = BoxFit.cover,
    this.fotoAdicional,
  });
  final List media;
  final String bucket;
  final bool expandida;
  final bool compacta, pagina;
  final BoxFit ajuste;
  final Widget? fotoAdicional;
  final VoidCallback? onAbrir;
  final ValueChanged<int>? onAbrirAnexo;
  @override
  State<MidiasAtividade> createState() => _MidiasAtividadeState();
}

class _MidiasAtividadeState extends State<MidiasAtividade> {
  final urls = <String, (Future<String>, DateTime)>{};
  bool _abrindoVideo = false;
  Future<String> url(String path) {
    final atual = DateTime.now();
    final cached = urls[path];
    if (cached != null && cached.$2.isAfter(atual)) return cached.$1;
    final future = Supabase.instance.client.storage
        .from(widget.bucket)
        .createSignedUrl(path, 60);
    urls[path] = (future, atual.add(const Duration(seconds: 50)));
    return future;
  }

  @override
  Widget build(BuildContext context) {
    final anexos = widget.media.whereType<Map>().where(
      (m) => m['path'] is String || m['storage'] is String,
    );
    if (widget.pagina && anexos.isNotEmpty) return _miniatura(anexos.first);
    if (widget.compacta) return _galeriaCompacta(anexos.toList());

    return Column(
      children: anexos.map((m) {
        final local = m['path'] as String?;
        final remote = m['storage'] as String?;
        final video = m['kind'] == 'video';
        if (remote == null && local == null) return const SizedBox.shrink();
        Widget content(String? address) {
          if (video) {
            if (widget.expandida) {
              return _VideoAtividade(address: address, local: local);
            }
            return OutlinedButton.icon(
              icon: const Icon(Icons.play_circle_outline),
              label: Text(
                widget.onAbrir != null ? 'Ver vídeo' : 'Reproduzir vídeo',
              ),
              onPressed: () async {
                if (widget.onAbrir != null) {
                  widget.onAbrir!();
                  return;
                }
                final playback = remote == null ? address : await url(remote);
                if (!context.mounted) return;
                await showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) =>
                      _VideoAtividade(address: playback, local: local),
                );
              },
            );
          }
          return ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: address == null
                ? Image.file(
                    File(local!),
                    height: widget.expandida ? null : 220,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, e, s) =>
                        const TextoStrider('Foto indisponível'),
                  )
                : Image.network(
                    address,
                    height: widget.expandida ? null : 220,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, e, s) =>
                        const TextoStrider('Foto indisponível'),
                  ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: remote == null
              ? content(null)
              : FutureBuilder<String>(
                  future: url(remote),
                  builder: (_, s) => s.hasError
                      ? const TextoStrider('Anexo indisponível')
                      : s.hasData
                      ? content(s.data)
                      : const LinearProgressIndicator(),
                ),
        );
      }).toList(),
    );
  }

  Widget _galeriaCompacta(List<Map> anexos) {
    final fotos =
        anexos.where((m) => m['kind'] != 'video').length +
        (widget.fotoAdicional == null ? 0 : 1);
    final temVideo = anexos.any((m) => m['kind'] == 'video');
    final tiles = <Widget>[
      if (widget.fotoAdicional case final foto?)
        InkWell(
          onTap: widget.onAbrirAnexo == null
              ? widget.onAbrir
              : () => widget.onAbrirAnexo!(0),
          child: foto,
        ),
      for (final (indice, anexo)
          in anexos.take(widget.fotoAdicional == null ? 4 : 3).indexed)
        _miniatura(
          anexo,
          abrir: widget.onAbrirAnexo == null
              ? null
              : () => widget.onAbrirAnexo!(
                  indice + (widget.fotoAdicional == null ? 0 : 1),
                ),
        ),
    ];
    final total = anexos.length + (widget.fotoAdicional == null ? 0 : 1);
    if (tiles.isEmpty) return const SizedBox.shrink();

    Widget tile(int index) => Expanded(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: tiles[index],
      ),
    );

    Widget linha(int primeiro) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [tile(primeiro), const SizedBox(width: 5), tile(primeiro + 1)],
    );

    final grade = switch (tiles.length) {
      1 => ClipRRect(borderRadius: BorderRadius.circular(10), child: tiles[0]),
      2 => linha(0),
      3 => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 2,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: tiles[0],
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [tile(1), const SizedBox(height: 5), tile(2)],
            ),
          ),
        ],
      ),
      _ => Column(
        children: [
          Expanded(child: linha(0)),
          const SizedBox(height: 5),
          Expanded(child: linha(2)),
        ],
      ),
    };
    return SizedBox(
      height: 158,
      child: Stack(
        fit: StackFit.expand,
        children: [
          grade,
          if (total > 2)
            Positioned(
              top: 8,
              left: 8,
              child: IgnorePointer(
                child: _SeloMidia(temVideo ? '$total anexos' : '$fotos fotos'),
              ),
            ),
          if (total > tiles.length)
            Positioned(
              bottom: 8,
              right: 8,
              child: InkWell(
                onTap: widget.onAbrir,
                child: _SeloMidia('+${total - tiles.length}'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _miniatura(Map anexo, {VoidCallback? abrir}) {
    final local = anexo['path'] as String?;
    final remoto = anexo['storage'] as String?;
    final video = anexo['kind'] == 'video';

    Widget conteudo(String? endereco, {bool carregando = false}) {
      Widget foto = const Icon(Icons.image_not_supported_outlined);
      if (carregando) {
        foto = const Center(child: CircularProgressIndicator(strokeWidth: 2));
      } else if (endereco != null) {
        foto = Image.network(
          endereco,
          fit: widget.ajuste,
          errorBuilder: (_, _, _) =>
              const Icon(Icons.image_not_supported_outlined),
        );
      } else if (local != null) {
        foto = Image.file(
          File(local),
          fit: widget.ajuste,
          errorBuilder: (_, _, _) =>
              const Icon(Icons.image_not_supported_outlined),
        );
      }
      return ColoredBox(
        color: const Color(0xFF202020),
        child: SizedBox.expand(
          child: video
              ? _CapaVideo(
                  key: ValueKey(endereco ?? local),
                  endereco: endereco,
                  local: local,
                  onPlay:
                      abrir ?? () => _abrirVideo(remoto: remoto, local: local),
                )
              : InkWell(
                  onTap: abrir ?? widget.onAbrir,
                  child: Semantics(
                    image: true,
                    label: 'Foto da corrida',
                    child: foto,
                  ),
                ),
        ),
      );
    }

    if (remoto == null) return conteudo(null);
    return FutureBuilder<String>(
      future: url(remoto),
      builder: (_, snapshot) => conteudo(
        snapshot.data,
        carregando: snapshot.connectionState != ConnectionState.done,
      ),
    );
  }

  Future<void> _abrirVideo({String? remoto, String? local}) async {
    if (_abrindoVideo) return;
    _abrindoVideo = true;
    try {
      final endereco = remoto == null ? null : await url(remoto);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _VideoAtividade(
          address: endereco,
          local: local,
          iniciarAoAbrir: true,
        ),
      );
    } catch (_) {
      if (remoto != null) urls.remove(remoto);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextoStrider(
            'Não foi possível abrir o vídeo. Tente novamente.',
          ),
        ),
      );
    } finally {
      _abrindoVideo = false;
    }
  }
}

class _SeloMidia extends StatelessWidget {
  const _SeloMidia(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Color(0xCC131313),
      borderRadius: BorderRadius.all(Radius.circular(7)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(
        texto,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

class _CapaVideo extends StatefulWidget {
  const _CapaVideo({
    super.key,
    required this.endereco,
    required this.local,
    required this.onPlay,
  });

  final String? endereco, local;
  final VoidCallback onPlay;

  @override
  State<_CapaVideo> createState() => _CapaVideoState();
}

class _CapaVideoState extends State<_CapaVideo> {
  VideoPlayerController? _controller;
  Future<void>? _pronto;

  @override
  void initState() {
    super.initState();
    final options = VideoPlayerOptions(mixWithOthers: true);
    final endereco = widget.endereco;
    final local = widget.local;
    if (endereco != null) {
      _controller = VideoPlayerController.networkUrl(
        Uri.parse(endereco),
        videoPlayerOptions: options,
      );
    } else if (local != null) {
      _controller = VideoPlayerController.file(
        File(local),
        videoPlayerOptions: options,
      );
    }

    if (_controller case final controller?) {
      _pronto = _preparar(controller);
    }
  }

  Future<void> _preparar(VideoPlayerController controller) async {
    await controller.initialize();
    if (mounted &&
        controller.value.duration > const Duration(milliseconds: 100)) {
      await controller.seekTo(const Duration(milliseconds: 100));
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _pronto,
    builder: (_, snapshot) {
      final controller = _controller;
      final video = controller?.value;
      final mostrarCapa =
          snapshot.connectionState == ConnectionState.done &&
          !snapshot.hasError &&
          video != null &&
          video.size.width > 0 &&
          video.size.height > 0;
      final seconds = video?.duration.inSeconds ?? 0;
      return InkWell(
        onTap: widget.onPlay,
        child: Semantics(
          label: 'Reproduzir vídeo da corrida',
          button: true,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (mostrarCapa && controller != null)
                ClipRect(
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox.fromSize(
                      size: video.size,
                      child: VideoPlayer(controller),
                    ),
                  ),
                ),
              const Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xAD131313),
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(9),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 34,
                    ),
                  ),
                ),
              ),
              if (seconds > 0)
                Positioned(
                  bottom: 8,
                  right: 8,
                  child: _SeloMidia(
                    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _VideoAtividade extends StatefulWidget {
  const _VideoAtividade({
    this.address,
    this.local,
    this.iniciarAoAbrir = false,
  });
  final String? address, local;
  final bool iniciarAoAbrir;
  @override
  State<_VideoAtividade> createState() => _VideoAtividadeState();
}

class _VideoAtividadeState extends State<_VideoAtividade> {
  late final VideoPlayerController controller;
  late final Future<void> ready;
  @override
  void initState() {
    super.initState();
    controller = widget.address != null
        ? VideoPlayerController.networkUrl(Uri.parse(widget.address!))
        : VideoPlayerController.file(File(widget.local!));
    ready = controller.initialize().then((_) async {
      if (mounted && widget.iniciarAoAbrir) await controller.play();
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: FutureBuilder<void>(
        future: ready,
        builder: (_, snapshot) {
          if (snapshot.hasError) {
            return const SizedBox(
              height: 180,
              child: Center(
                child: TextoStrider(
                  'Vídeo indisponível ou formato não suportado.',
                ),
              ),
            );
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .65,
                ),
                child: AspectRatio(
                  aspectRatio: controller.value.aspectRatio,
                  child: VideoPlayer(controller),
                ),
              ),
              VideoProgressIndicator(controller, allowScrubbing: true),
              ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: controller,
                builder: (_, v, child) => IconButton(
                  tooltip: v.isPlaying ? 'Pausar' : 'Reproduzir',
                  icon: Icon(
                    v.isPlaying ? Icons.pause_circle : Icons.play_circle,
                  ),
                  onPressed: () =>
                      v.isPlaying ? controller.pause() : controller.play(),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
