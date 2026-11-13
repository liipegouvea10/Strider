import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../servico_feed.dart';
import '../servico_social.dart';
import '../ui/card_corrida.dart';
import '../ui/strider_ui.dart';
import 'tela_publicar_corrida.dart';
import 'tela_amigos.dart';

class TelaFeed extends StatefulWidget {
  const TelaFeed({super.key, this.service, this.embedded = false});
  final ServicoFeed? service;
  final bool embedded;
  @override
  State<TelaFeed> createState() => _TelaFeedState();
}

class _TelaFeedState extends State<TelaFeed> {
  late final _service = widget.service ?? ServicoFeed();
  final _items = <Map<String, dynamic>>[];
  String _filter = 'community', _region = '';
  String? _error;
  bool _loading = true;
  int _request = 0;
  Map<String, dynamic>? _next;
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      _region = await _service.regiao();
    } catch (_) {
      /* Feed global se a preferência não carregar. */
    }
    if (mounted) await _load();
  }

  Future<void> _load({bool more = false}) async {
    final version = ++_request;
    setState(() {
      _loading = true;
      _error = null;
      if (!more) {
        _items.clear();
        _next = null;
      }
    });
    try {
      final page = await _service.pagina('strider_feed', {
        'p_filter': _filter,
        'p_region': _region,
        'p_cursor': more ? _next : null,
      });
      if (mounted && version == _request) {
        setState(() {
          final ids = _items.map((p) => p['id']).toSet();
          _items.addAll(itensFeed(page).where((p) => !ids.contains(p['id'])));
          _next = page['next_cursor'] == null
              ? null
              : Map<String, dynamic>.from(page['next_cursor'] as Map);
        });
      }
    } catch (e) {
      if (mounted && version == _request) {
        setState(() => _error = ServicoSocial.erro(e));
      }
    } finally {
      if (mounted && version == _request) setState(() => _loading = false);
    }
  }

  Future<void> _cidade() async {
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _DialogoCidade(initial: _region),
    );
    if (!mounted || value == null) return;
    try {
      await _service.salvarRegiao(value);
      if (mounted) {
        setState(() => _region = value);
        await _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    }
  }

  Future<void> _comentarios(Map<String, dynamic> post) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: .88,
        child: ComentariosCorrida(
          postId: post['id'] as String,
          service: _service,
        ),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.embedded
        ? null
        : AppBar(
            title: const Text('Feed de Corridas'),
            actions: [
              IconButton(
                tooltip: 'Meus Amigos',
                icon: const Icon(Icons.people_outline),
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => TelaAmigos(service: _service),
                    ),
                  );
                  if (mounted) await _load();
                },
              ),
              IconButton(
                tooltip: 'Publicar corrida',
                icon: const Icon(Icons.add_a_photo_outlined),
                onPressed: () async {
                  final published = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const TelaPublicarCorrida(),
                    ),
                  );
                  if (mounted && published == true) await _load();
                },
              ),
            ],
          ),
    body: RefreshIndicator(
      onRefresh: () => _load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
        children: [
          if (widget.embedded)
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'FEED DE CORRIDAS',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  tooltip: 'Meus Amigos',
                  icon: const Icon(Icons.people_outline),
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => TelaAmigos(service: _service),
                      ),
                    );
                    if (mounted) _load();
                  },
                ),
                IconButton(
                  tooltip: 'Publicar corrida',
                  icon: const Icon(Icons.add_a_photo_outlined),
                  onPressed: () async {
                    final published = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TelaPublicarCorrida(),
                      ),
                    );
                    if (mounted && published == true) _load();
                  },
                ),
              ],
            ),
          const Text(
            'CADA CORRIDA\nTEM UMA HISTÓRIA.',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 28,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            children: [
              ChoiceChip(
                label: const Text('Para Você / Proximidade'),
                selected: _filter == 'community',
                onSelected: (_) {
                  setState(() => _filter = 'community');
                  _load();
                },
              ),
              ChoiceChip(
                label: const Text('Amigos'),
                selected: _filter == 'friends',
                onSelected: (_) {
                  setState(() => _filter = 'friends');
                  _load();
                },
              ),
            ],
          ),
          if (_filter == 'community')
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _cidade,
                icon: const Icon(Icons.location_city_outlined, size: 18),
                label: Text(
                  _region.isEmpty
                      ? 'Definir cidade para priorizar a região'
                      : _region,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          const SizedBox(height: 12),
          ..._items.map(
            (post) => Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: CardCorrida(
                key: ValueKey(post['id']),
                post: post,
                onCurtir: (liked) async {
                  final result = await _service.curtir(
                    post['id'] as String,
                    liked,
                  );
                  post.addAll(result);
                  return result;
                },
                onComentarios: () => _comentarios(post),
              ),
            ),
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (!_loading && _error == null && _items.isEmpty)
            PremiumCard(
              child: Text(
                _filter == 'friends'
                    ? 'Quando seus amigos publicarem corridas, elas aparecerão aqui. Amplie sua rede em Meus Amigos.'
                    : 'A comunidade está pronta para sua primeira história. Salve uma corrida e publique sua conquista.',
                style: const TextStyle(color: Colors.white60),
              ),
            ),
          if (_error != null)
            TextButton(
              onPressed: () => _load(more: _items.isNotEmpty),
              child: Text('$_error Tentar novamente'),
            ),
          if (_next != null && !_loading)
            OutlinedButton(
              onPressed: () => _load(more: true),
              child: const Text('VER MAIS CORRIDAS'),
            ),
        ],
      ),
    ),
  );
}

class _DialogoCidade extends StatefulWidget {
  const _DialogoCidade({required this.initial});
  final String initial;
  @override
  State<_DialogoCidade> createState() => _DialogoCidadeState();
}

class _DialogoCidadeState extends State<_DialogoCidade> {
  late final TextEditingController _ctrl;
  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Sua região'),
    content: TextField(
      controller: _ctrl,
      maxLength: 80,
      decoration: const InputDecoration(
        labelText: 'Cidade / UF',
        hintText: 'Rio de Janeiro / RJ',
        helperText: 'Opcional. Não informe endereço.',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('CANCELAR'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
        child: const Text('SALVAR'),
      ),
    ],
  );
}

class ComentariosCorrida extends StatefulWidget {
  const ComentariosCorrida({super.key, required this.postId, this.service});
  final String postId;
  final ServicoFeed? service;
  @override
  State<ComentariosCorrida> createState() => _ComentariosCorridaState();
}

class _ComentariosCorridaState extends State<ComentariosCorrida> {
  late final _service = widget.service ?? ServicoFeed();
  final _text = TextEditingController();
  final _items = <Map<String, dynamic>>[];
  String _commentId = const Uuid().v4();
  String? _lastAttempt;
  bool _loading = false, _sending = false;
  String? _error;
  Map<String, dynamic>? _next;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _service.pagina('strider_comments', {
        'p_post': widget.postId,
        'p_cursor': more ? _next : null,
      });
      if (mounted) {
        setState(() {
          if (!more) _items.clear();
          final ids = _items.map((p) => p['id']).toSet();
          _items.addAll(itensFeed(page).where((p) => !ids.contains(p['id'])));
          _next = page['next_cursor'] == null
              ? null
              : Map<String, dynamic>.from(page['next_cursor'] as Map);
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _enviar() async {
    final text = _text.text.trim();
    if (_sending || text.isEmpty || text.length > 500) return;
    if (_lastAttempt != text) {
      _commentId = const Uuid().v4();
      _lastAttempt = text;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await _service.comentar(widget.postId, _commentId, text);
      if (!mounted) return;
      _text.clear();
      _commentId = const Uuid().v4();
      _lastAttempt = null;
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      18,
      0,
      18,
      MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: SafeArea(
      top: false,
      child: Column(
        children: [
          const Text(
            'COMENTÁRIOS',
            style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView(
              reverse: true,
              children: [
                ..._items.map(
                  (c) => ListTile(
                    contentPadding: const EdgeInsets.symmetric(vertical: 4),
                    leading: StriderAvatar(
                      avatar: c['avatar'] as String,
                      prestigio: (c['prestige'] as num?)?.toInt() ?? 0,
                      frameId: c['frame'] as String?,
                      radius: 18,
                    ),
                    title: Text(
                      c['name'] as String,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      c['body'] as String,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
                if (_next != null && !_loading)
                  TextButton(
                    onPressed: () => _load(more: true),
                    child: const Text('COMENTÁRIOS ANTERIORES'),
                  ),
                if (_loading) const Center(child: CircularProgressIndicator()),
                if (!_loading && _items.isEmpty && _error == null)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('Seja o primeiro a incentivar esta corrida.'),
                  ),
              ],
            ),
          ),
          if (_error != null)
            TextButton(
              onPressed: () => _load(),
              child: Text(
                _error!,
                style: const TextStyle(color: StriderUI.amber),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  enabled: !_sending,
                  maxLength: 500,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Deixe seu incentivo…',
                  ),
                  onSubmitted: (_) => _enviar(),
                ),
              ),
              IconButton(
                tooltip: 'Enviar comentário',
                onPressed: _sending ? null : _enviar,
                icon: const Icon(Icons.send_rounded, color: StriderUI.green),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
