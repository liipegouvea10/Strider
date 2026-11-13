import 'dart:async';
import 'package:flutter/material.dart';
import '../servico_feed.dart';
import '../servico_social.dart';
import '../ui/strider_ui.dart';

class TelaAmigos extends StatefulWidget {
  const TelaAmigos({super.key, this.service});
  final ServicoFeed? service;
  @override
  State<TelaAmigos> createState() => _TelaAmigosState();
}

class _TelaAmigosState extends State<TelaAmigos> {
  late final _service = widget.service ?? ServicoFeed();
  final _search = TextEditingController();
  Timer? _debounce;
  final _items = <Map<String, dynamic>>[];
  bool _buscar = false, _loading = false;
  String? _busy, _error;
  int _version = 0;
  int? _next;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    final query = _buscar ? _search.text.trim() : '';
    final version = ++_version;
    if (_buscar && query.length < 2) {
      setState(() {
        _items.clear();
        _loading = false;
        _error = null;
        _next = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      if (!more) {
        _items.clear();
        _next = null;
      }
    });
    try {
      final page = await _service.pagina('strider_people', {
        'p_query': query,
        'p_offset': more ? _next : 0,
      });
      if (mounted && version == _version) {
        setState(() {
          _items.addAll(itensFeed(page));
          _next = page['next_offset'] as int?;
        });
      }
    } catch (e) {
      if (mounted && version == _version) {
        setState(() => _error = ServicoSocial.erro(e));
      }
    } finally {
      if (mounted && version == _version) setState(() => _loading = false);
    }
  }

  Future<void> _action(Map<String, dynamic> person, String action) async {
    if (_busy != null) return;
    setState(() => _busy = person['id'] as String);
    try {
      await _service.amizade(person['id'] as String, action);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Meus Amigos')),
    body: RefreshIndicator(
      onRefresh: () => _load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 40),
        children: [
          const Text(
            'CORRA COM\nSUA REDE.',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 32,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 10,
            children: [
              ChoiceChip(
                label: const Text('Minha rede'),
                selected: !_buscar,
                onSelected: (_) {
                  _debounce?.cancel();
                  setState(() => _buscar = false);
                  _load();
                },
              ),
              ChoiceChip(
                label: const Text('Buscar corredores'),
                selected: _buscar,
                onSelected: (_) {
                  setState(() => _buscar = true);
                  _load();
                },
              ),
            ],
          ),
          if (_buscar) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _search,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Buscar pelo nome',
                hintText: 'Digite pelo menos 2 caracteres',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) {
                _debounce?.cancel();
                // Invalida respostas da pesquisa anterior imediatamente.
                _version++;
                _debounce = Timer(
                  const Duration(milliseconds: 350),
                  () => _load(),
                );
              },
            ),
          ],
          const SizedBox(height: 20),
          if (_error != null)
            TextButton(
              onPressed: () => _load(),
              child: Text('$_error Tentar novamente'),
            ),
          if (!_loading && _items.isEmpty && _error == null)
            Text(
              _buscar
                  ? 'Busque corredores pelo nome para ampliar sua rede.'
                  : 'Sua rede começa com um convite. Busque um corredor para adicionar.',
              style: const TextStyle(color: Colors.white54),
            ),
          if (!_buscar) ...[
            ..._section('CONVITES RECEBIDOS', 'incoming'),
            ..._section('CONVITES ENVIADOS', 'outgoing'),
            ..._section('AMIGOS', 'friends'),
          ] else
            ..._items.map(_person),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_next != null && !_loading)
            TextButton(
              onPressed: () => _load(more: true),
              child: const Text('CARREGAR MAIS'),
            ),
        ],
      ),
    ),
  );

  List<Widget> _section(String title, String relation) {
    final people = _items.where((p) => p['relation'] == relation).toList();
    if (people.isEmpty) return [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 12),
        child: Text(
          title,
          style: const TextStyle(
            color: Colors.white54,
            fontWeight: FontWeight.w700,
            fontSize: 11,
            letterSpacing: 1,
          ),
        ),
      ),
      ...people.map(_person),
    ];
  }

  Widget _person(Map<String, dynamic> p) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: PremiumCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              StriderAvatar(
                avatar: p['avatar'] as String,
                prestigio: (p['prestige'] as num?)?.toInt() ?? 0,
                frameId: p['frame'] as String?,
                radius: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  p['name'] as String,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 8,
              children: switch (p['relation']) {
                'incoming' => [
                  _button(p, 'reject', 'RECUSAR'),
                  _button(p, 'accept', 'ACEITAR'),
                ],
                'outgoing' => [_button(p, 'cancel', 'CANCELAR CONVITE')],
                'friends' => [_button(p, 'remove', 'REMOVER AMIZADE')],
                _ => [_button(p, 'request', 'ADICIONAR AMIGO')],
              },
            ),
          ),
        ],
      ),
    ),
  );
  Widget _button(Map<String, dynamic> p, String action, String label) =>
      TextButton(
        onPressed: _busy != null ? null : () => _action(p, action),
        child: Text(
          _busy == p['id'] ? 'AGUARDE…' : label,
          style: const TextStyle(fontSize: 11),
        ),
      );
}
