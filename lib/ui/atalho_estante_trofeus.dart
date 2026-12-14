import 'package:flutter/material.dart';

import '../modelos/modelo_trofeu.dart';
import '../servico_feed.dart';
import '../telas/tela_estante_trofeus.dart';
import 'atalho_perfil_quadrado.dart';
import 'prateleira_trofeus.dart';
import 'strider_ui.dart';

class AtalhoEstanteTrofeus extends StatefulWidget {
  const AtalhoEstanteTrofeus({
    super.key,
    required this.user,
    this.nome,
    this.service,
    this.trofeusLocais,
    this.revisao = 0,
    this.builder,
    this.visualPerfil = false,
  });

  final String? user, nome;
  final ServicoFeed? service;
  final List<Map<String, dynamic>>? trofeusLocais;
  final int revisao;
  final Widget Function(VoidCallback onTap)? builder;
  final bool visualPerfil;

  @override
  State<AtalhoEstanteTrofeus> createState() => _AtalhoEstanteTrofeusState();
}

class _AtalhoEstanteTrofeusState extends State<AtalhoEstanteTrofeus> {
  late final _service = widget.service ?? ServicoFeed();
  List<ItemEstante>? _itens;
  Future<List<ItemEstante>>? _emCurso;

  @override
  void initState() {
    super.initState();
    if (widget.builder == null) _atualizar();
  }

  @override
  void didUpdateWidget(covariant AtalhoEstanteTrofeus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revisao != widget.revisao) _atualizar();
  }

  Future<void> _atualizar() async {
    if (widget.user == null) return;
    try {
      await _buscar();
    } catch (_) {
      // A estante mostra a opção de tentar novamente quando for aberta.
    }
  }

  Future<List<ItemEstante>> _buscar() =>
      _emCurso ??= _consultar().whenComplete(() {
        _emCurso = null;
      });

  Future<List<ItemEstante>> _consultar() async {
    final usuario = widget.user;
    if (usuario == null) return itensLocaisEstanteStrider(widget.trofeusLocais);
    final itens = await carregarEstanteStrider(_service, usuario);
    if (mounted && usuario == widget.user) setState(() => _itens = itens);
    return itens;
  }

  void _abrirEstante(List<ItemEstante>? itens) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => TelaEstanteTrofeus(
          carregar: _buscar,
          itensIniciais: itens,
          nomeCorredor: widget.nome,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final itens = widget.user == null
        ? itensLocaisEstanteStrider(widget.trofeusLocais)
        : _itens;
    void abrir() => _abrirEstante(itens);
    if (widget.builder case final builder?) return builder(abrir);
    final concluidos = itens?.where((t) => t.conquistado).length;
    return AtalhoPerfilQuadrado(
      icone: Icons.emoji_events_outlined,
      titulo: 'Estante de troféus',
      cor: StriderUI.emphasis,
      subtitulo: itens != null && itens.isNotEmpty
          ? '$concluidos de ${itens.length} conquistados'
          : null,
      onTap: abrir,
      visualPerfil: widget.visualPerfil,
    );
  }
}

List<ItemEstante> itensLocaisEstanteStrider(
  List<Map<String, dynamic>>? trofeus,
) {
  final fontes = [
    ...?trofeus,
    {
      'id': 'du8',
      'title': 'Invicto da Semana',
      'category': 'Duelos',
      'description': 'Vença ao menos um duelo na semana sem derrotas.',
      'rarity': 'lendario',
      'unlocked': false,
    },
    for (final medalha in trofeusCorrida)
      {
        ...medalha,
        'category': 'Prateleira',
        'rarity': switch (medalha['id']) {
          'rpg_sunrise' || 'rpg_night' => 'incomum',
          'rpg_storm' || 'rpg_wind' => 'epico',
          _ => 'raro',
        },
        'unlocked': false,
      },
  ];
  return fontes.where(trofeuAtivo).map(ItemEstante.deMapa).toList();
}

Future<List<ItemEstante>> carregarEstanteStrider(
  ServicoFeed service,
  String usuario,
) async {
  Iterable<Map<String, dynamic>> mapas(Map<String, dynamic> dados) =>
      (dados['items'] as List? ?? const []).whereType<Map>().map(
        (map) => Map<String, dynamic>.from(map),
      );

  final Iterable<Map<String, dynamic>> itens;
  if (usuario == service.owner) {
    final base = await service.pagina('strider_achievements');
    final especiais = await service.pagina('strider_rpg_trophies');
    itens = [...mapas(base), ...mapas(especiais)];
  } else {
    itens = mapas(
      await service.pagina('strider_public_trophies', {'p_user': usuario}),
    );
  }
  return {
    for (final mapa in itens.where(trofeuAtivo))
      mapa['id']: ItemEstante.deMapa(mapa),
  }.values.toList();
}
