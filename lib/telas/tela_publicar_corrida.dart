import 'package:strider/l10n/texto_strider.dart';
import '../social/termos_strider.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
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
  final _titulo = TextEditingController();
  final _caption = TextEditingController(), _region = TextEditingController();
  final _id = const Uuid().v4();
  final _draftPhotos = <String>{};
  List<Map<String, dynamic>>? _runs;
  String? _run, _photo, _error, _postExistente;
  bool _consultando = false, _consultaPendente = false;
  int _consulta = 0;
  String _visibility = 'friends';
  bool _shareRoute = false, _shareMap = false, _busy = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    unawaited(_limparFotos());
    _titulo.dispose();
    _caption.dispose();
    _region.dispose();
    super.dispose();
  }

  Future<void> _limparFotos() async {
    for (final path in _draftPhotos) {
      await ServicoFeed.apagarRascunhoFeed(path);
    }
  }

  Future<void> _load() async {
    try {
      _service.conferir();
      final runs = await ServicoArmazenamento.carregarCorridas();
      if (!mounted) return;
      _service.conferir();
      final run = runs.any((r) => r['id'] == widget.runId)
          ? widget.runId
          : runs.firstOrNull?['id'] as String?;
      setState(() => _runs = runs);
      await _selecionarCorrida(run);
    } catch (e) {
      if (mounted) setState(() => _error = ServicoSocial.erro(e));
    }
  }

  Future<void> _selecionarCorrida(String? run) async {
    final consulta = ++_consulta;
    final selecionada = _runs?.where((r) => r['id'] == run).firstOrNull;
    final atividade = selecionada?['atividade'] as Map?;
    setState(() {
      _run = run;
      _postExistente = null;
      _consultando = run != null;
      _consultaPendente = false;
      _error = null;
      _photo = null;
      _shareRoute = false;
      _shareMap = false;
      _visibility = 'friends';
      _titulo.text = atividade?['title'] as String? ?? '';
      _caption.text = atividade?['description'] as String? ?? '';
      _region.clear();
    });
    if (run == null) return;
    try {
      final post =
          await _service
                  .chamar('strider_my_run_post', {
                    'p_expected_user': _service.owner,
                    'p_run': run,
                  })
                  .timeout(const Duration(seconds: 5))
              as Map?;
      if (!mounted || _consulta != consulta) return;
      if (post != null) {
        setState(() {
          _postExistente = post['id'] as String;
          _visibility = post['visibility'] as String;
          _shareMap = post['share_map'] == true;
          _shareRoute = !_shareMap && post['share_route'] == true;
          _region.text = post['region'] as String? ?? '';
        });
        return;
      }
    } catch (_) {
      if (!mounted || _consulta != consulta) return;
      // A atividade privada ou legada ainda pode entrar na fila de publicação.
      // A atividade publicada automaticamente precisa da consulta para ser editada.
      setState(
        () => _consultaPendente =
            atividade?['visibility'] == 'public' ||
            atividade?['visibility'] == 'clan',
      );
      return;
    } finally {
      if (mounted && _consulta == consulta) {
        setState(() => _consultando = false);
      }
    }

    try {
      final region = await _service.regiao().timeout(
        const Duration(seconds: 3),
      );
      if (mounted &&
          _consulta == consulta &&
          _postExistente == null &&
          _region.text.isEmpty) {
        _region.text = region;
      }
    } catch (_) {
      // A região é opcional.
    }
  }

  Future<void> _foto(bool camera) async {
    setState(() => _busy = true);
    try {
      _service.conferir();
      final imagem = await ImagePicker().pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (imagem == null || !mounted) return;
      final bytes = await compute(prepararFoto, {
        'bytes': await imagem.readAsBytes(),
        'circle': false,
      });
      if (bytes.length > 5242880) {
        throw StateError('Escolha uma foto menor que 5 MB.');
      }
      _service.conferir();
      final arquivo = await ServicoFeed.arquivoRascunhoFeed(video: false);
      _draftPhotos.add(arquivo.path);
      await arquivo.writeAsBytes(bytes, flush: true);
      if (!mounted) {
        await ServicoFeed.apagarRascunhoFeed(arquivo.path);
        return;
      }
      setState(() => _photo = arquivo.path);
    } catch (e) {
      if (mounted) setState(() => _error = ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publicar() async {
    if (_busy || _consultando || _consultaPendente || _run == null) return;
    final legenda = [
      _titulo.text.trim(),
      _caption.text.trim(),
    ].where((texto) => texto.isNotEmpty).join('\n\n');
    if (_postExistente == null && legenda.runes.length > 1000) {
      setState(
        () => _error = 'Use até 1.000 caracteres entre o título e a legenda.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await aceitarTermosComunidade(context, _service.owner) || !mounted) {
        return;
      }
      if (_postExistente case final post?) {
        await _service.chamar('strider_update_run_post_sharing', {
          'p_expected_user': _service.owner,
          'p_post': post,
          'p_visibility': _visibility,
          'p_region': _region.text.trim(),
          'p_share_route': _shareRoute || _shareMap,
          'p_share_map': _shareMap,
        });
        if (!mounted) return;
        setState(() => _busy = false);
        Navigator.pop(context, true);
        return;
      }
      final photo = _photo;
      final enviada = await _service.publicarComFila(_id, {
        'run': _run,
        'caption': legenda,
        'visibility': _visibility,
        'region': _region.text.trim(),
        'share_route': _shareRoute || _shareMap,
        if (_shareMap) 'share_map': true,
        if (photo != null) 'arquivo': photo,
      });
      if (photo != null) _draftPhotos.remove(photo);
      if (!mounted) return;
      if (!enviada) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: TextoStrider(
              'Sem internet no momento. Sua corrida já foi salva no seu perfil e será publicada no Feed automaticamente assim que a conexão voltar.',
            ),
          ),
        );
      }
      setState(() => _busy = false);
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      final mensagem = e.toString();
      if (mensagem.contains('strider_posts_user_id_run_id_key') ||
          mensagem.contains('post_activity_once') ||
          mensagem.contains('Publication unavailable')) {
        await _selecionarCorrida(_run);
        if (!mounted || _postExistente != null) return;
      }
      setState(() {
        _error = mensagem.contains('Sync run first')
            ? 'Seu treino está salvo. Conecte-se à internet para sincronizá-lo antes de publicar.'
            : ServicoSocial.erro(e);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(
        title: TextoStrider(
          _postExistente == null ? 'Seu pós-treino' : 'Editar publicação',
        ),
      ),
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
                if (_postExistente == null &&
                    !_consultando &&
                    !_consultaPendente) ...[
                  const TextoStrider(
                    'CORRIDA SALVA.\nCOMPARTILHE A CONQUISTA.',
                    style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 12),
                  const TextoStrider(
                    'Publicar é opcional. O treino permanece no seu histórico mesmo se você sair desta tela.',
                    style: TextStyle(color: Colors.white54),
                  ),
                  const SizedBox(height: 24),
                ],
                if (_runs!.isEmpty)
                  const TextoStrider(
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
                    onChanged: _busy || _consultando
                        ? null
                        : _selecionarCorrida,
                  ),
                if (_consultando)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_consultaPendente)
                  TextButton(
                    onPressed: () => _selecionarCorrida(_run),
                    child: const TextoStrider(
                      'Conecte-se para verificar a publicação. Tentar novamente',
                    ),
                  )
                else if (_run != null) ...[
                  if (_postExistente == null) ...[
                    const SizedBox(height: 20),
                    TextField(
                      controller: _titulo,
                      enabled: !_busy,
                      maxLength: 120,
                      decoration: const InputDecoration(
                        labelText: 'Título da publicação',
                      ),
                    ),
                    const SizedBox(height: 12),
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
                          label: const TextoStrider('GALERIA'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : () => _foto(true),
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const TextoStrider('CÂMERA'),
                        ),
                      ],
                    ),
                    if (_photo != null) ...[
                      const SizedBox(height: 12),
                      Image.file(File(_photo!), height: 200, fit: BoxFit.cover),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() => _photo = null),
                        child: const TextoStrider('REMOVER FOTO'),
                      ),
                    ],
                  ],
                  const SizedBox(height: 20),
                  DropdownButtonFormField<String>(
                    key: ValueKey((_run, _postExistente)),
                    initialValue: _visibility,
                    decoration: const InputDecoration(
                      labelText: 'Quem pode ver?',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: 'friends',
                        child: TextoStrider('Conexões mútuas'),
                      ),
                      const DropdownMenuItem(
                        value: 'public',
                        child: TextoStrider('Comunidade do Strider'),
                      ),
                      if (_postExistente != null)
                        const DropdownMenuItem(
                          value: 'clan',
                          child: TextoStrider('Meu clã'),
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
                    value: _shareMap,
                    onChanged: _busy
                        ? null
                        : (v) => setState(() {
                            _shareMap = v ?? false;
                            if (_shareMap) _shareRoute = false;
                          }),
                    title: const TextoStrider(
                      'Mostrar o mapa da corrida no Feed',
                    ),
                    subtitle: const TextoStrider(
                      'Inclui o mapa das ruas e o percurso GPS. O início e o fim da rota ficam ocultos.',
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _shareRoute,
                    onChanged: _busy
                        ? null
                        : (v) => setState(() {
                            _shareRoute = v ?? false;
                            if (_shareRoute) _shareMap = false;
                          }),
                    title: const TextoStrider(
                      'Compartilhar o traçado aproximado',
                    ),
                    subtitle: const TextoStrider(
                      'No Feed, mostra só o desenho, com o início e o fim ocultos. O percurso ainda pode ser reconhecido.',
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: StriderUI.emphasis),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy || _run == null ? null : _publicar,
                    child: TextoStrider(
                      _busy
                          ? 'SALVANDO…'
                          : _postExistente == null
                          ? 'PUBLICAR CORRIDA'
                          : 'SALVAR ALTERAÇÕES',
                    ),
                  ),
                ],
                TextButton(
                  onPressed: _busy ? null : () => Navigator.pop(context, false),
                  child: const TextoStrider('AGORA NÃO'),
                ),
                const SizedBox(height: 20),
              ],
            ),
    ),
  );
}
