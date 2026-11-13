import 'dart:async';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../servico_armazenamento.dart';
import '../servico_feed.dart';
import '../servico_social.dart';
import '../ui/card_corrida.dart';
import '../ui/strider_ui.dart';

class TelaPublicarCorrida extends StatefulWidget {
  const TelaPublicarCorrida({super.key, this.runId});
  final String? runId;
  @override
  State<TelaPublicarCorrida> createState() => _TelaPublicarCorridaState();
}

class _TelaPublicarCorridaState extends State<TelaPublicarCorrida> {
  final _service = ServicoFeed();
  final _caption = TextEditingController(), _region = TextEditingController();
  final _id = const Uuid().v4();
  final _draftPhotos = <String>{};
  List<Map<String, dynamic>>? _runs;
  String? _run, _photo, _error;
  String _visibility = 'friends';
  bool _shareRoute = false, _busy = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    unawaited(_limparFotos());
    _caption.dispose();
    _region.dispose();
    super.dispose();
  }

  Future<void> _limparFotos() async {
    for (final path in _draftPhotos) {
      try {
        final removable = await _service.chamar('strider_discard_post_photo', {
          'p_path': path,
        });
        if (removable == true) {
          await _service.client.storage.from('strider-media').remove([path]);
        }
      } catch (_) {
        /* Uma foto publicada nunca é removida; falhas deixam rascunho privado. */
      }
    }
  }

  Future<void> _load() async {
    try {
      _service.conferir();
      final runs = await ServicoArmazenamento.carregarCorridas();
      String region = '';
      try {
        region = await _service.regiao();
      } catch (_) {
        /* Treino local continua disponível offline. */
      }
      if (!mounted) return;
      _service.conferir();
      setState(() {
        _runs = runs;
        _run = runs.any((r) => r['id'] == widget.runId)
            ? widget.runId
            : runs.firstOrNull?['id'] as String?;
        _region.text = region;
      });
    } catch (e) {
      if (mounted) setState(() => _error = ServicoSocial.erro(e));
    }
  }

  Future<void> _foto(bool camera) async {
    setState(() => _busy = true);
    try {
      _service.conferir();
      final path = await ServicoSocial.instance.escolherFoto(
        'post',
        camera: camera,
      );
      if (mounted && path != null) {
        _service.conferir();
        _draftPhotos.add(path);
        setState(() => _photo = path);
      }
    } catch (e) {
      if (mounted) setState(() => _error = ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publicar() async {
    if (_busy || _run == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _service.publicar(
        id: _id,
        run: _run!,
        caption: _caption.text.trim(),
        visibility: _visibility,
        region: _region.text.trim(),
        shareRoute: _shareRoute,
        photo: _photo,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e.toString().contains('Sync run first')
              ? 'Seu treino está salvo. Conecte-se à internet para sincronizá-lo antes de publicar.'
              : e.toString().contains('strider_posts_user_id_run_id_key') ||
                    e.toString().contains('Conflicting post')
              ? 'Esta corrida já foi publicada.'
              : ServicoSocial.erro(e),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Seu pós-treino')),
      body: _runs == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : TextButton(
                      onPressed: _load,
                      child: Text('$_error Tentar novamente'),
                    ),
            )
          : ListView(
              padding: const EdgeInsets.all(22),
              children: [
                const Text(
                  'CORRIDA SALVA.\nCOMPARTILHE A CONQUISTA.',
                  style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Publicar é opcional. O treino permanece no seu histórico mesmo se você sair desta tela.',
                  style: TextStyle(color: Colors.white54),
                ),
                const SizedBox(height: 24),
                if (_runs!.isEmpty)
                  const Text(
                    'Complete e salve uma corrida para publicar no feed.',
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: _run,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Corrida salva',
                    ),
                    items: _runs!
                        .map(
                          (r) => DropdownMenuItem(
                            value: r['id'] as String,
                            child: Text(
                              '${(r['distanciaKm'] as num).toStringAsFixed(2)} km · ${tempoFeed(r['segundosTotais'] as num)} · ${quandoFeed(r['data'] as String)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _run = value),
                  ),
                const SizedBox(height: 20),
                TextField(
                  controller: _caption,
                  enabled: !_busy,
                  maxLength: 1000,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Legenda',
                    hintText: 'Como foi superar o seu limite hoje?',
                  ),
                ),
                Wrap(
                  spacing: 12,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _foto(false),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('GALERIA'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _foto(true),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('CÂMERA'),
                    ),
                  ],
                ),
                if (_photo != null) ...[
                  const SizedBox(height: 12),
                  FotoFeed(path: _photo!),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _photo = null),
                    child: const Text('REMOVER FOTO'),
                  ),
                ],
                const SizedBox(height: 20),
                DropdownButtonFormField<String>(
                  initialValue: _visibility,
                  decoration: const InputDecoration(
                    labelText: 'Quem pode ver?',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'friends',
                      child: Text('Somente amigos'),
                    ),
                    DropdownMenuItem(
                      value: 'public',
                      child: Text('Comunidade do Strider'),
                    ),
                  ],
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _visibility = v!),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _region,
                  enabled: !_busy,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Cidade / UF (opcional)',
                    helperText:
                        'Ex.: Rio de Janeiro / RJ. Não informe endereço.',
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _shareRoute,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _shareRoute = v ?? false),
                  title: const Text('Compartilhar o traçado aproximado'),
                  subtitle: const Text(
                    'Sem coordenadas GPS e com as extremidades removidas. O desenho ainda pode tornar o percurso reconhecível.',
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: StriderUI.amber),
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy || _run == null ? null : _publicar,
                  child: Text(_busy ? 'PUBLICANDO…' : 'PUBLICAR CORRIDA'),
                ),
                TextButton(
                  onPressed: _busy ? null : () => Navigator.pop(context, false),
                  child: const Text('AGORA NÃO'),
                ),
                const SizedBox(height: 20),
              ],
            ),
    ),
  );
}
