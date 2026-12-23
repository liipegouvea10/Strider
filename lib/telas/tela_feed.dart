import 'package:strider/l10n/texto_strider.dart';
import '../social/menu_moderacao.dart';
import '../social/termos_strider.dart';
import '../social/curtidas_publicacao.dart';
import '../ui/botao_seguir.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../servico_feed.dart';
import '../servico_social.dart';
import '../ui/card_corrida.dart';
import '../ui/strider_ui.dart';
import '../ui/feedback_strider.dart';
import '../social/tela_criar_post.dart';
import '../social/acoes_publicacao.dart';
import 'tela_amigos.dart';
import 'tela_desafios.dart';
import 'detalhes_corrida.dart';

Future<void> _abrirPerfilFeed(
  BuildContext context,
  ServicoFeed service,
  Object? id,
) async {
  if (id is! String || id.isEmpty) return;
  FocusScope.of(context).unfocus();
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => PerfilCorredor(id: id, service: service),
    ),
  );
}

Future<void> abrirPublicacao(
  BuildContext context,
  ServicoFeed service,
  Map<String, dynamic> post, {
  int paginaInicial = 0,
  ValueChanged<Map<String, dynamic>>? onComentarioExcluido,
}) async {
  try {
    final dados = await service.pagina('strider_post_detail', {
      'p_post': post['id'],
    });
    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => dados['post_type'] == 'social'
            ? TelaPublicacaoExpandida(
                post: dados,
                service: service,
                onComentarioExcluido: onComentarioExcluido,
              )
            : DetalhesCorrida(
                dados,
                mapaEmPerspectiva: true,
                paginaInicial: paginaInicial,
              ),
      ),
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
    }
  }
}

class TelaFeed extends StatefulWidget {
  const TelaFeed({
    super.key,
    this.service,
    this.embedded = false,
    this.introducao,
  });
  final ServicoFeed? service;
  final bool embedded;
  final Widget? introducao;
  @override
  State<TelaFeed> createState() => _TelaFeedState();
}

class _TelaFeedState extends State<TelaFeed> {
  late final _service = widget.service ?? ServicoFeed();
  final _items = <Map<String, dynamic>>[];
  Map<String, dynamic> _perfil = {};
  String _filter = 'community';
  String? _error;
  bool _loading = true, _abrindoPublicacao = false;
  int _request = 0;
  Map<String, dynamic>? _next;
  StreamSubscription<void>? _sub;
  Timer? _debounce;
  final _excluindo = <String>{}, _seguindo = <String>{};
  @override
  void initState() {
    super.initState();
    _load();
    _carregarPerfil();
    try {
      _sub = _service.observarFeed().listen((_) {
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 350), () {
          if (mounted) _load();
        });
      });
    } catch (_) {}
  }

  Future<void> _abrirPost(
    Map<String, dynamic> post, {
    int paginaInicial = 0,
  }) async {
    if (_abrindoPublicacao) return;
    _abrindoPublicacao = true;
    try {
      await abrirPublicacao(
        context,
        _service,
        post,
        paginaInicial: paginaInicial,
        onComentarioExcluido: (estado) =>
            _atualizarComentarios(post['id'], estado),
      );
    } finally {
      _abrindoPublicacao = false;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _carregarPerfil() async {
    try {
      final p = await _service.pagina('strider_social_profile', {
        'p_id': _service.owner,
      });
      if (mounted) setState(() => _perfil = p);
    } catch (_) {}
  }

  Future<void> _load({bool more = false}) async {
    if (more && _loading) return;
    final version = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _service.pagina('strider_feed', {
        'p_filter': _filter,
        'p_region': '',
        'p_cursor': more ? _next : null,
      });
      if (mounted && version == _request) {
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
      if (mounted && version == _request) {
        setState(() => _error = ServicoSocial.erro(e));
      }
    } finally {
      if (mounted && version == _request) setState(() => _loading = false);
    }
  }

  Future<void> _novo([String? media]) async {
    if (_service.owner == null) return;
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TelaCriarPost(
          service: _service,
          perfil: _perfil,
          midiaInicial: media,
        ),
      ),
    );
    if (mounted && done == true) await _load();
  }

  Future<void> _rede() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => TelaAmigos(service: _service)),
    );
    if (mounted) await _load();
  }

  Future<void> _seguir(Map<String, dynamic> p) async {
    final id = p['user_id'] as String;
    if (_seguindo.contains(id)) return;
    setState(() => _seguindo.add(id));
    try {
      final seguir = p['following'] != true;
      if (!seguir &&
          !await confirmarDeixarDeSeguir(
            context,
            nome: p['name'],
            avatar: p['avatar'],
            moldura: p['frame'],
          )) {
        return;
      }
      if (!mounted) return;
      await _service.seguir(id, seguir);
      if (mounted) {
        setState(() {
          for (final post in _items.where((v) => v['user_id'] == id)) {
            post['following'] = seguir;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    } finally {
      if (mounted) setState(() => _seguindo.remove(id));
    }
  }

  Future<bool> _excluir(Map<String, dynamic> post) async {
    final id = post['id'] as String;
    if (_excluindo.contains(id) || post['user_id'] != _service.owner) {
      return false;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: const TextoStrider(
          'Tem certeza que deseja excluir esta atividade?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const TextoStrider('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const TextoStrider(
              'Excluir',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return false;
    _excluindo.add(id);
    try {
      await _service.chamar('strider_delete_feed_activity', {'p_id': id});
      if (mounted) setState(() => _items.removeWhere((p) => p['id'] == id));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    } finally {
      _excluindo.remove(id);
    }
    return false;
  }

  void _atualizarComentarios(String id, Map<String, dynamic> estado) {
    if (!mounted) return;
    setState(() {
      for (final post in _items.where((post) => post['id'] == id)) {
        post.addAll(estado);
      }
    });
  }

  Future<void> _perfilNoFeed(Object? id) async {
    await _abrirPerfilFeed(context, _service, id);
    if (mounted) await _load();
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
          postId: post['id'],
          service: _service,
          perfil: _perfil,
          onComentarioExcluido: (estado) =>
              _atualizarComentarios(post['id'], estado),
        ),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.embedded ? null : AppBar(title: const TextoStrider('Feed')),
    body: RefreshIndicator(
      onRefresh: () => _load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          36 + (widget.embedded ? MediaQuery.paddingOf(context).bottom : 0),
        ),
        children: [
          if (widget.introducao case final introducao?)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: introducao,
            ),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final f in {
                      'community': 'Explorar',
                      'following': 'Seguindo',
                    }.entries)
                      ChoiceChip(
                        label: TextoStrider(f.value),
                        selected: _filter == f.key,
                        onSelected: (_) {
                          setState(() {
                            _filter = f.key;
                            _items.clear();
                            _next = null;
                          });
                          _load();
                        },
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: mensagemStrider(context, 'Encontrar corredores'),
                onPressed: _rede,
                icon: const Icon(Icons.person_add_alt_1_outlined),
              ),
              IconButton(
                tooltip: mensagemStrider(context, 'Criar publicação'),
                onPressed: () => _novo(),
                icon: const Icon(Icons.add_box_outlined),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (widget.embedded) const AtalhoDesafioFeed(),
          PremiumCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: ToqueStrider(
                    onTap: () => _novo(),
                    child: Row(
                      children: [
                        StriderAvatar(
                          avatar: _perfil['avatar'] ?? '🏃',
                          frameId: _perfil['frame'],
                          prestigio: _perfil['prestige'] ?? 0,
                          radius: 20,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: TextoStrider(
                            'Escreva algo ou compartilhe um treino...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: mensagemStrider(context, 'Foto'),
                  onPressed: () => _novo('photo'),
                  icon: const Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 21,
                  ),
                ),
                IconButton(
                  tooltip: mensagemStrider(context, 'Vídeo'),
                  onPressed: () => _novo('video'),
                  icon: const Icon(Icons.videocam_outlined, size: 21),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final (index, post) in _items.indexed) ...[
            if (index > 0) const Divider(height: 1, color: Colors.white12),
            Dismissible(
              key: ValueKey('delete-${post['id']}'),
              direction: post['user_id'] == _service.owner
                  ? DismissDirection.endToStart
                  : DismissDirection.none,
              confirmDismiss: (_) => _excluir(post),
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.all(20),
                color: Colors.red.withValues(alpha: .15),
                child: const Icon(
                  Icons.delete_outline,
                  color: Colors.redAccent,
                ),
              ),
              child: CardCorrida(
                key: ValueKey(post['id']),
                post: post,
                resumoNoFeed: true,
                acoesCabecalho: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (post['user_id'] != _service.owner)
                      BotaoSeguir(
                        discreto: true,
                        following: post['following'] == true,
                        onTap: _seguindo.contains(post['user_id'])
                            ? null
                            : () => _seguir(post),
                      ),
                    MenuPublicacao(
                      post: post,
                      service: _service,
                      onBloqueado: (id) {
                        setState(
                          () => _items.removeWhere((p) => p['user_id'] == id),
                        );
                        _load();
                      },
                    ),
                  ],
                ),
                onPerfil: () => _perfilNoFeed(post['user_id']),
                onPerfilComentario: _perfilNoFeed,
                onAbrir: () => _abrirPost(post),
                onAbrirAnexo: (i) => _abrirPost(post, paginaInicial: i),
                onCompartilhar: () => compartilharPublicacao(context, post),
                onCurtidas: () =>
                    abrirCurtidas(context, post['id'], service: _service),
                onCurtir: (liked) async {
                  final result = await _service.curtir(post['id'], liked);
                  post.addAll(result);
                  return result;
                },
                onComentarios: () => _comentarios(post),
              ),
            ),
          ],
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: LinearProgressIndicator(),
            ),
          if (!_loading && _error == null && _items.isEmpty)
            PremiumCard(
              child: Text(
                _filter == 'following'
                    ? 'As publicações de quem você segue e as suas aparecem aqui.'
                    : 'Compartilhe sua primeira história com a comunidade.',
              ),
            ),
          if (_error != null)
            TextButton(
              onPressed: () => _load(),
              child: Text('$_error · Tentar novamente'),
            ),
          if (_next != null && !_loading)
            OutlinedButton(
              onPressed: () => _load(more: true),
              child: const TextoStrider('VER MAIS PUBLICAÇÕES'),
            ),
        ],
      ),
    ),
  );
}

class TelaPublicacaoExpandida extends StatelessWidget {
  const TelaPublicacaoExpandida({
    super.key,
    required this.post,
    this.service,
    this.onComentarioExcluido,
  });
  final Map<String, dynamic> post;
  final ServicoFeed? service;
  final ValueChanged<Map<String, dynamic>>? onComentarioExcluido;
  @override
  Widget build(BuildContext context) {
    final rede = service ?? ServicoFeed();
    return Scaffold(
      appBar: AppBar(
        title: const TextoStrider('Publicação'),
        actions: [
          IconButton(
            tooltip: mensagemStrider(context, 'Compartilhar publicação'),
            onPressed: () => compartilharPublicacao(context, post),
            icon: const Icon(Icons.ios_share_outlined),
          ),
          MenuPublicacao(
            post: post,
            service: rede,
            onBloqueado: (_) => Navigator.pop(context),
          ),
        ],
      ),
      body: ComentariosCorrida(
        postId: post['id'],
        service: rede,
        ajustarTeclado: false,
        onComentarioExcluido: onComentarioExcluido,
        cabecalho: CardCorrida(
          post: post,
          somenteLeitura: true,
          expandido: true,
          onAbrir: () {},
          onPerfil: () => _abrirPerfilFeed(context, rede, post['user_id']),
          onCurtir: (_) async => {},
          onComentarios: () {},
        ),
      ),
    );
  }
}

class ComentariosCorrida extends StatefulWidget {
  const ComentariosCorrida({
    super.key,
    required this.postId,
    this.service,
    this.perfil = const {},
    this.cabecalho,
    this.ajustarTeclado = true,
    this.onComentarioExcluido,
  });
  final String postId;
  final Map<String, dynamic> perfil;
  final Widget? cabecalho;
  final bool ajustarTeclado;
  final ValueChanged<Map<String, dynamic>>? onComentarioExcluido;
  final ServicoFeed? service;
  @override
  State<ComentariosCorrida> createState() => _ComentariosCorridaState();
}

class _ComentariosCorridaState extends State<ComentariosCorrida> {
  late final _service = widget.service ?? ServicoFeed();
  late Map<String, dynamic> _perfilAtual = Map.from(widget.perfil);
  final _text = TextEditingController();
  final _scroll = ScrollController();
  StreamSubscription<void>? _sub;
  Timer? _timer;
  int _request = 0;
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
    if (_perfilAtual.isEmpty) _carregarAvatar();
    try {
      _sub = _service.observarFeed().listen((_) {
        _timer?.cancel();
        _timer = Timer(const Duration(milliseconds: 300), () {
          if (mounted) _load();
        });
      });
    } catch (_) {}
  }

  Future<void> _carregarAvatar() async {
    try {
      final p = await _service.pagina('strider_social_profile', {
        'p_id': _service.owner,
      });
      if (mounted) setState(() => _perfilAtual = p);
    } catch (_) {
      /* O campo de comentário continua disponível. */
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    _sub?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (_loading && more) return;
    final version = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _service.pagina('strider_comments', {
        'p_post': widget.postId,
        'p_cursor': more ? _next : null,
      });
      if (mounted && version == _request) {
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
      if (mounted && version == _request) {
        setState(() => _error = ServicoSocial.erro(e));
      }
    } finally {
      if (mounted && version == _request) setState(() => _loading = false);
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
      if (!await aceitarTermosComunidade(context, _service.owner) || !mounted) {
        return;
      }
      await _service.comentar(widget.postId, _commentId, text);
      if (!mounted) return;
      _text.clear();
      _commentId = const Uuid().v4();
      _lastAttempt = null;
      await _load();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<bool> _confirmarExclusao(String id) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const TextoStrider('Excluir comentário'),
        content: const TextoStrider(
          'Você deseja excluir esta mensagem? Tem certeza?',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white70),
            onPressed: () => Navigator.pop(context, false),
            child: const TextoStrider('Cancelar'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(context, true),
            child: const TextoStrider('Excluir'),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return false;
    final onExcluido = widget.onComentarioExcluido;
    try {
      final estado = await _service.excluirComentario(widget.postId, id);
      if (mounted) {
        setState(() {
          _request++;
          _loading = false;
          _items.removeWhere((comentario) => comentario['id'] == id);
        });
      }
      onExcluido?.call(estado);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    }
    // A lista remove o item após a confirmação do servidor.
    return false;
  }

  Widget _avatarComentario(Map<String, dynamic> comentario) {
    final avatar = StriderAvatar(
      avatar: comentario['avatar'] as String,
      prestigio: (comentario['prestige'] as num?)?.toInt() ?? 0,
      frameId: comentario['frame'] as String?,
      radius: 18,
    );
    final id = comentario['user_id'];
    if (id is! String || id.isEmpty) return avatar;
    return Tooltip(
      message: "Ver perfil de ${comentario['name']}",
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () async {
          await _abrirPerfilFeed(context, _service, id);
          if (mounted) await _load();
        },
        child: avatar,
      ),
    );
  }

  Widget _linhaComentario(Map<String, dynamic> comentario, Widget linha) {
    final id = comentario['id'];
    final autor = _service.owner;
    if (id is! String || autor == null || comentario['user_id'] != autor) {
      return linha;
    }
    return Dismissible(
      key: ValueKey(id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmarExclusao(id),
      background: const ColoredBox(
        color: Color(0xFFB32637),
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: EdgeInsetsDirectional.only(end: 16),
            child: Icon(
              Icons.delete_outline,
              color: Colors.white,
              semanticLabel: 'Excluir',
            ),
          ),
        ),
      ),
      child: linha,
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      18,
      0,
      18,
      widget.ajustarTeclado ? MediaQuery.viewInsetsOf(context).bottom : 0,
    ),
    child: SafeArea(
      top: false,
      child: Column(
        children: [
          const TextoStrider(
            'COMENTÁRIOS',
            style: TextStyle(
              fontFamily: StriderUI.font,
              fontFeatures: [FontFeature.tabularFigures()],
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView(
              controller: _scroll,
              children: [
                if (widget.cabecalho != null) widget.cabecalho!,
                ..._items.reversed.map(
                  (c) => _linhaComentario(
                    c,
                    Column(
                      children: [
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                          trailing:
                              _service.owner != null &&
                                  c['user_id'] is String &&
                                  c['user_id'] != _service.owner
                              ? MenuModeracao(
                                  service: _service,
                                  tipo: 'comment',
                                  id: c['id'],
                                  autor: c['user_id'],
                                  rotulo: 'comentário',
                                  aoBloquear: () => unawaited(_load()),
                                )
                              : null,
                          leading: _avatarComentario(c),
                          title: Wrap(
                            spacing: 8,
                            runSpacing: 3,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                c['name'] as String,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (c['created_at'] is String)
                                Text(
                                  quandoFeed(c['created_at']),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.white38,
                                  ),
                                ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              c['body'] as String,
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ),
                        ),
                        const Divider(
                          height: 1,
                          indent: 52,
                          color: Color(0x195D5D5D),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_next != null && !_loading)
                  TextButton(
                    onPressed: () => _load(more: true),
                    child: const TextoStrider('COMENTÁRIOS ANTERIORES'),
                  ),
                if (_loading) const Center(child: CircularProgressIndicator()),
                if (!_loading && _items.isEmpty && _error == null)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: TextoStrider('Seja o primeiro a comentar.'),
                  ),
              ],
            ),
          ),
          if (_error != null)
            TextButton(
              onPressed: () => _load(),
              child: Text(
                _error!,
                style: const TextStyle(color: StriderUI.emphasis),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8, top: 6),
                child: StriderAvatar(
                  avatar: _perfilAtual['avatar'] ?? '🏃',
                  frameId: _perfilAtual['frame'],
                  radius: 16,
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _text,
                  enabled: !_sending,
                  maxLength: 500,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hint: TextoStrider('Adicione um comentário...'),
                  ),
                  onSubmitted: (_) => _enviar(),
                ),
              ),
              IconButton(
                tooltip: mensagemStrider(context, 'Enviar comentário'),
                onPressed: _sending ? null : _enviar,
                icon: const Icon(Icons.send_rounded, color: StriderUI.primary),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
