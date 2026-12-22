import 'package:flutter/material.dart';
import 'package:strider/l10n/texto_strider.dart';

import '../servico_feed.dart';
import '../servico_social.dart';
import '../ui/molduras_clan.dart';
import '../ui/strider_ui.dart';
import 'telas_social.dart' show TelaClan;

class TelaExplorarClas extends StatefulWidget {
  const TelaExplorarClas({super.key, this.service});

  final ServicoFeed? service;

  @override
  State<TelaExplorarClas> createState() => _TelaExplorarClasState();
}

class _TelaExplorarClasState extends State<TelaExplorarClas> {
  late final _service = widget.service ?? ServicoFeed();
  final _busca = TextEditingController();
  final _clas = <Map<String, dynamic>>[];
  String _termo = '', _escopo = 'all', _ordem = 'name';
  String _cidade = '', _bairro = '';
  String? _erro;
  int _revisao = 0;
  int? _proximaPagina;
  bool _carregando = false;

  static const _escopos = {
    'all': 'Todos',
    'following': 'De quem sigo',
    'followers': 'Dos meus seguidores',
  };

  static const _ordens = {
    'name': 'Nome',
    'nearby': 'Mais próximos',
    'members': 'Mais integrantes',
  };

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  void _buscar(String texto) {
    _termo = texto.trim();
    _carregar();
  }

  Future<void> _carregar({int offset = 0}) async {
    final revisao = ++_revisao;
    setState(() {
      _carregando = true;
      _erro = null;
      if (offset == 0) {
        _clas.clear();
        _proximaPagina = null;
      }
    });
    try {
      final pagina = await _service.pagina('strider_explore_clans', {
        'p_search': _termo,
        'p_scope': _escopo,
        'p_sort': _ordem,
        'p_city': _cidade,
        'p_neighborhood': _bairro,
        'p_offset': offset,
      });
      if (!mounted || revisao != _revisao) return;
      final ids = _clas.map((cla) => cla['id']).toSet();
      setState(() {
        for (final cla in (pagina['items'] as List).cast<Map>()) {
          if (ids.add(cla['id'])) _clas.add(Map<String, dynamic>.from(cla));
        }
        _proximaPagina = (pagina['next_offset'] as num?)?.toInt();
      });
    } catch (erro) {
      if (!mounted || revisao != _revisao) return;
      setState(() => _erro = ServicoSocial.erro(erro));
    } finally {
      if (mounted && revisao == _revisao) {
        setState(() => _carregando = false);
      }
    }
  }

  Future<void> _ordenar(String ordem) async {
    if (ordem == 'nearby') {
      final regiao = await showDialog<(String, String)>(
        context: context,
        builder: (_) => _SelecionarRegiao(cidade: _cidade, bairro: _bairro),
      );
      if (!mounted || regiao == null) return;
      _cidade = regiao.$1;
      _bairro = regiao.$2;
    }
    _ordem = ordem;
    _termo = _busca.text.trim();
    await _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final proximaPagina = _proximaPagina;
    return Scaffold(
      appBar: AppBar(title: const TextoStrider('Explorar clãs')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
            child: TextField(
              controller: _busca,
              textInputAction: TextInputAction.search,
              maxLength: 80,
              onChanged: (texto) => setState(() {}),
              onSubmitted: _buscar,
              decoration: InputDecoration(
                hintText: mensagemStrider(context, 'Buscar clã por nome'),
                counterText: '',
                prefixIcon: IconButton(
                  tooltip: mensagemStrider(context, 'Buscar'),
                  onPressed: () => _buscar(_busca.text),
                  icon: const Icon(Icons.search, color: StriderUI.activeText),
                ),
                suffixIcon: _busca.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: mensagemStrider(context, 'Limpar busca'),
                        onPressed: () {
                          _busca.clear();
                          _buscar('');
                        },
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Wrap(
              spacing: 8,
              children: [
                for (final escopo in _escopos.entries)
                  ChoiceChip(
                    label: TextoStrider(escopo.value),
                    showCheckmark: true,
                    selected: _escopo == escopo.key,
                    onSelected: (selecionado) {
                      if (!selecionado) return;
                      _escopo = escopo.key;
                      _buscar(_busca.text);
                    },
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                PopupMenuButton<String>(
                  tooltip: mensagemStrider(context, 'Ordenar clãs'),
                  initialValue: _ordem,
                  onSelected: _ordenar,
                  itemBuilder: (_) => [
                    for (final ordem in _ordens.entries)
                      PopupMenuItem(
                        value: ordem.key,
                        child: TextoStrider(ordem.value),
                      ),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Icon(Icons.sort, size: 20, color: StriderUI.activeText),
                        SizedBox(width: 6),
                        TextoStrider('Ordenar'),
                        Icon(Icons.expand_more, size: 18),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _ordem == 'nearby'
                        ? [_cidade, if (_bairro.isNotEmpty) _bairro].join(' · ')
                        : mensagemStrider(context, _ordens[_ordem]!),
                    style: const TextStyle(color: StriderUI.secondary),
                  ),
                ),
              ],
            ),
          ),
          if (_carregando && _clas.isEmpty) const LinearProgressIndicator(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _carregar,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                itemCount: _clas.length + 1,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, color: Colors.white12),
                itemBuilder: (context, indice) {
                  if (indice < _clas.length) return _linha(_clas[indice]);
                  if (_erro case final String erro) {
                    return ListTile(
                      title: Text(erro),
                      subtitle: const TextoStrider('Tentar novamente'),
                      onTap: () => _carregar(offset: proximaPagina ?? 0),
                    );
                  }
                  if (_carregando && _clas.isEmpty) return const SizedBox();
                  if (_clas.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: TextoStrider('Nenhum clã encontrado.'),
                    );
                  }
                  return proximaPagina == null
                      ? const SizedBox()
                      : TextButton(
                          onPressed: _carregando
                              ? null
                              : () => _carregar(offset: proximaPagina),
                          child: TextoStrider(
                            _carregando ? 'Carregando…' : 'Carregar mais clãs',
                          ),
                        );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _linha(Map<String, dynamic> cla) {
    final integrantes = (cla['members'] as num).toInt();
    final regiao = [
      cla['neighborhood'],
      cla['city'],
    ].whereType<String>().where((texto) => texto.isNotEmpty).join(', ');
    final total = integrantes == 1
        ? mensagemStrider(context, '1 integrante')
        : mensagemStrider(context, '{count} integrantes', {
            'count': integrantes,
          });
    return ListTile(
      minVerticalPadding: 12,
      contentPadding: EdgeInsets.zero,
      leading: AvatarClan(
        clan: cla,
        radius: 23,
        cor: StriderUI.corMoldura(cla['frame'] as String?),
      ),
      title: Text(
        cla['name'] as String,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(regiao.isEmpty ? total : [regiao, total].join(' · ')),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) =>
              TelaClan(clan: Map<String, dynamic>.from(cla), service: _service),
        ),
      ),
    );
  }
}

class _SelecionarRegiao extends StatefulWidget {
  const _SelecionarRegiao({required this.cidade, required this.bairro});

  final String cidade, bairro;

  @override
  State<_SelecionarRegiao> createState() => _SelecionarRegiaoState();
}

class _SelecionarRegiaoState extends State<_SelecionarRegiao> {
  final _form = GlobalKey<FormState>();
  late String _cidade = widget.cidade;
  late String _bairro = widget.bairro;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const TextoStrider('Escolher região'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: _cidade,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: mensagemStrider(context, 'Cidade'),
                counterText: '',
              ),
              validator: (valor) => valor == null || valor.trim().isEmpty
                  ? mensagemStrider(context, 'Informe a cidade.')
                  : null,
              onSaved: (valor) => _cidade = valor!.trim(),
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: _bairro,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: mensagemStrider(context, 'Bairro (opcional)'),
                counterText: '',
              ),
              onSaved: (valor) => _bairro = valor!.trim(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const TextoStrider('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final form = _form.currentState!;
            if (!form.validate()) return;
            form.save();
            Navigator.pop(context, (_cidade, _bairro));
          },
          child: const TextoStrider('Aplicar'),
        ),
      ],
    );
  }
}
