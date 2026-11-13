import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

/// Signed URLs are short-lived and storage checks activity visibility on issuance.
class MidiasAtividade extends StatefulWidget {
  const MidiasAtividade({super.key, required this.media});
  final List media;
  @override
  State<MidiasAtividade> createState() => _MidiasAtividadeState();
}

class _MidiasAtividadeState extends State<MidiasAtividade> {
  final urls = <String, Future<String>>{};
  Future<String> url(String path) => urls.putIfAbsent(
    path,
    () => Supabase.instance.client.storage
        .from('strider-activities')
        .createSignedUrl(path, 300),
  );
  @override
  Widget build(BuildContext context) => Column(
    children: widget.media.whereType<Map>().map((m) {
      final local = m['path'] as String?;
      final remote = m['storage'] as String?;
      final video = m['kind'] == 'video';
      if (remote == null && local == null) return const SizedBox.shrink();
      Widget content(String? address) {
        if (video) {
          return OutlinedButton.icon(
            icon: const Icon(Icons.play_circle_outline),
            label: const Text('Reproduzir vídeo'),
            onPressed: () async {
              await showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => _VideoAtividade(address: address, local: local),
              );
            },
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: address == null
              ? Image.file(
                  File(local!),
                  height: 220,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, e, s) => const Text('Foto indisponível'),
                )
              : Image.network(
                  address,
                  height: 220,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, e, s) => const Text('Foto indisponível'),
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
                    ? const Text('Anexo indisponível')
                    : s.hasData
                    ? content(s.data)
                    : const LinearProgressIndicator(),
              ),
      );
    }).toList(),
  );
}

class _VideoAtividade extends StatefulWidget {
  const _VideoAtividade({this.address, this.local});
  final String? address, local;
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
    ready = controller.initialize();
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
                child: Text('Vídeo indisponível ou formato não suportado.'),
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
