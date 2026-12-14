import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../ui/feedback_strider.dart';
import '../ui/strider_ui.dart';
import '../ui/trofeu_premium.dart';

enum NivelEstante {
  comum('Comuns', Color(0xFFCDCDCD)),
  incomum('Incomuns', Color(0xFFDDDDDD)),
  raro('Raros', Color(0xFFAFAFAF)),
  epico('Épicos', Color(0xFFB4B4B4)),
  lendario('Lendários', Color(0xFFE4E4E4));

  const NivelEstante(this.rotulo, this.cor);
  final String rotulo;
  final Color cor;
}

class ItemEstante {
  const ItemEstante({
    required this.id,
    required this.titulo,
    required this.meta,
    required this.categoria,
    required this.nivel,
    required this.conquistado,
    this.data,
  });

  final String id, titulo, meta, categoria;
  final NivelEstante nivel;
  final bool conquistado;
  final DateTime? data;

  factory ItemEstante.deMapa(Map<String, dynamic> mapa) => ItemEstante(
    id: mapa['id'] as String,
    titulo: mapa['title'] as String,
    meta: mapa['description'] as String,
    categoria: switch (mapa['category']) {
      'Prateleira' || 'RPG de corrida' => 'Medalhas especiais',
      'Velocidade' => 'Ritmo',
      'Corridas' => 'Atividades',
      final String categoria => categoria,
      _ => 'Medalhas especiais',
    },
    nivel: NivelEstante.values.firstWhere(
      (nivel) => nivel.name == mapa['rarity'],
      orElse: () => NivelEstante.comum,
    ),
    conquistado: mapa['unlocked'] == true,
    data: DateTime.tryParse(mapa['unlocked_at'] as String? ?? ''),
  );

  static const categoriasEmOrdem = [
    'Distância',
    'Atividades',
    'Ritmo',
    'Duelos',
    'Medalhas especiais',
  ];

  static int comparar(ItemEstante a, ItemEstante b) {
    final regra = a.nivel.index.compareTo(b.nivel.index);
    if (regra != 0) return regra;
    final categoria = categoriasEmOrdem
        .indexOf(a.categoria)
        .compareTo(categoriasEmOrdem.indexOf(b.categoria));
    if (categoria != 0) return categoria;
    final padrao = RegExp(r'\d+$');
    final primeiro = int.tryParse(padrao.firstMatch(a.id)?.group(0) ?? '');
    final segundo = int.tryParse(padrao.firstMatch(b.id)?.group(0) ?? '');
    if (primeiro != null && segundo != null) return primeiro.compareTo(segundo);
    return a.titulo.compareTo(b.titulo);
  }
}

class TelaEstanteTrofeus extends StatefulWidget {
  const TelaEstanteTrofeus({
    super.key,
    required this.carregar,
    this.itensIniciais,
    this.nomeCorredor,
  });

  final Future<List<ItemEstante>> Function() carregar;
  final List<ItemEstante>? itensIniciais;
  final String? nomeCorredor;

  @override
  State<TelaEstanteTrofeus> createState() => _TelaEstanteTrofeusState();
}

class _TelaEstanteTrofeusState extends State<TelaEstanteTrofeus> {
  List<ItemEstante>? _itens;
  String? _categoria;
  bool _ocupado = false;
  bool _falhou = false;

  @override
  void initState() {
    super.initState();
    _itens = widget.itensIniciais;
    if (_itens == null) _carregar();
  }

  Future<void> _carregar() async {
    if (_ocupado) return;
    setState(() {
      _ocupado = true;
      _falhou = false;
    });
    try {
      final catalogo = await widget.carregar();
      if (!mounted) return;
      setState(() {
        _itens = catalogo;
        if (!catalogo.any((item) => item.categoria == _categoria)) {
          _categoria = null;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _falhou = true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _abrirFicha(ItemEstante item) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: StriderUI.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      side: BorderSide(color: StriderUI.outlineSuave, width: .65),
    ),
    builder: (_) => _FichaTrofeu(item),
  );

  @override
  Widget build(BuildContext context) {
    final itens = _itens;
    return Scaffold(
      appBar: AppBar(title: const TextoStrider('Galeria de troféus')),
      body: itens == null
          ? Center(
              child: _falhou
                  ? TextButton(
                      onPressed: _carregar,
                      child: const TextoStrider(
                        'Não foi possível carregar. Tentar novamente',
                      ),
                    )
                  : const CircularProgressIndicator(),
            )
          : RefreshIndicator(
              onRefresh: _carregar,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 26),
                children: [
                  if (widget.nomeCorredor case final nome?) ...[
                    Text(nome, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    '${itens.where((t) => t.conquistado).length} de ${itens.length} conquistados',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  ProgressoRelevo(
                    label: 'Progresso da coleção',
                    value: itens.isEmpty
                        ? 0
                        : itens.where((t) => t.conquistado).length /
                              itens.length,
                  ),
                  const SizedBox(height: 16),
                  _filtro(itens),
                  if (_falhou)
                    TextButton(
                      onPressed: _carregar,
                      child: const TextoStrider('Tentar atualizar a estante'),
                    ),
                  const SizedBox(height: 16),
                  if (itens.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: TextoStrider('Catálogo de troféus indisponível.'),
                    ),
                  for (final nivel in NivelEstante.values)
                    if (itens.any(
                      (item) =>
                          item.nivel == nivel &&
                          (_categoria == null || item.categoria == _categoria),
                    ))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _Prateleira(
                          nivel: nivel,
                          itens: [
                            for (final item in itens)
                              if (item.nivel == nivel &&
                                  (_categoria == null ||
                                      item.categoria == _categoria))
                                item,
                          ]..sort(ItemEstante.comparar),
                          onAbrir: _abrirFicha,
                        ),
                      ),
                ],
              ),
            ),
    );
  }

  Widget _filtro(List<ItemEstante> itens) {
    final encontradas = itens.map((item) => item.categoria).toSet();
    final categorias = [
      ...ItemEstante.categoriasEmOrdem.where(encontradas.contains),
      ...encontradas.where((c) => !ItemEstante.categoriasEmOrdem.contains(c)),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: StriderUI.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: StriderUI.outlineSuave, width: .65),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: _categoria ?? '',
            isExpanded: true,
            dropdownColor: StriderUI.surface,
            borderRadius: BorderRadius.circular(14),
            onChanged: (value) =>
                setState(() => _categoria = value == '' ? null : value),
            items: [
              const DropdownMenuItem(
                value: '',
                child: TextoStrider('Todas as categorias'),
              ),
              for (final categoria in categorias)
                DropdownMenuItem(value: categoria, child: Text(categoria)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Prateleira extends StatelessWidget {
  const _Prateleira({
    required this.nivel,
    required this.itens,
    required this.onAbrir,
  });

  final NivelEstante nivel;
  final List<ItemEstante> itens;
  final ValueChanged<ItemEstante> onAbrir;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: StriderUI.bg,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: StriderUI.dividerSuave, width: .65),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 7),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [StriderUI.surfaceRaised, StriderUI.surface],
              ),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: StriderUI.divider, width: .6),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 19,
                    decoration: BoxDecoration(
                      color: nivel.cor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      nivel.rotulo,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, box) {
            final escala = MediaQuery.textScalerOf(context).scale(14);
            final colunas = escala > 24
                ? 1
                : box.maxWidth >= 310 && escala <= 19
                ? 3
                : 2;
            return Column(
              children: [
                for (var inicio = 0; inicio < itens.length; inicio += colunas)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 1, 8, 8),
                    child: Column(
                      children: [
                        DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: RadialGradient(
                              center: Alignment.bottomCenter,
                              radius: 1.12,
                              colors: [StriderUI.surface, StriderUI.bg],
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (var coluna = 0; coluna < colunas; coluna++)
                                Expanded(
                                  child: inicio + coluna < itens.length
                                      ? _PecaNaEstante(
                                          item: itens[inicio + coluna],
                                          onTap: () =>
                                              onAbrir(itens[inicio + coluna]),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                            ],
                          ),
                        ),
                        const _BasePrateleira(),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _BasePrateleira extends StatelessWidget {
  const _BasePrateleira();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        height: 8,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
          border: Border.all(color: StriderUI.divider, width: .6),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF474747), Color(0xFF272727), StriderUI.surface],
          ),
        ),
      ),
      Container(
        height: 5,
        decoration: const BoxDecoration(
          color: StriderUI.surface,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(4)),
        ),
        alignment: Alignment.topCenter,
        child: FractionallySizedBox(
          widthFactor: .82,
          child: Container(
            height: 1.5,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  Color(0xFFA3A3A3),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _PecaNaEstante extends StatelessWidget {
  const _PecaNaEstante({required this.item, required this.onTap});
  final ItemEstante item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${item.titulo}, ${item.conquistado ? 'desbloqueado' : 'bloqueado'}',
    onTap: onTap,
    excludeSemantics: true,
    child: ToqueStrider(
      radius: 10,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(3, 5, 3, 0),
        child: Column(
          children: [
            _ArteTrofeu(item: item, altura: 77),
            Container(
              width: double.infinity,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
              constraints: BoxConstraints(
                minHeight:
                    MediaQuery.textScalerOf(context).scale(11) * 3.36 + 9,
              ),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [StriderUI.surfaceRaised, StriderUI.surface],
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(4),
                ),
                border: Border.all(color: StriderUI.divider, width: .6),
              ),
              child: Text(
                item.titulo,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.12,
                  fontWeight: FontWeight.w700,
                  color: item.conquistado
                      ? Colors.white
                      : const Color(0xFFBFBFBF),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ArteTrofeu extends StatelessWidget {
  const _ArteTrofeu({required this.item, required this.altura});
  final ItemEstante item;
  final double altura;

  @override
  Widget build(BuildContext context) {
    final imagem = Image.asset(
      'assets/trofeus/${item.id}.png',
      fit: BoxFit.contain,
      cacheWidth: (altura * MediaQuery.devicePixelRatioOf(context)).ceil(),
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) =>
          TrofeuPremium(unlocked: true, color: item.nivel.cor, size: altura),
    );
    return SizedBox(
      height: altura,
      width: altura * 1.16,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (item.conquistado)
            imagem
          else
            ColorFiltered(
              colorFilter: const ColorFilter.matrix([
                .17,
                .29,
                .05,
                0,
                5,
                .17,
                .29,
                .05,
                0,
                7,
                .17,
                .29,
                .05,
                0,
                8,
                0,
                0,
                0,
                1,
                0,
              ]),
              child: imagem,
            ),
          if (!item.conquistado)
            Align(
              alignment: Alignment.bottomRight,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: StriderUI.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: StriderUI.outlineSuave, width: .65),
                ),
                child: Icon(
                  Icons.lock_outline,
                  color: Colors.white70,
                  size: altura >= 120 ? 21 : 13,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FichaTrofeu extends StatelessWidget {
  const _FichaTrofeu(this.item);
  final ItemEstante item;

  @override
  Widget build(BuildContext context) {
    final conquistado = item.conquistado;
    final data = item.data?.toLocal();
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Fechar',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ),
            _ArteTrofeu(item: item, altura: 150),
            const SizedBox(height: 10),
            Text(
              item.titulo,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Chip(
              avatar: Icon(
                conquistado ? Icons.check : Icons.lock_outline,
                size: 17,
              ),
              label: Text(conquistado ? 'Desbloqueado' : 'Bloqueado'),
              side: BorderSide(
                color: conquistado
                    ? StriderUI.primary
                    : const Color(0xFF707070),
              ),
            ),
            const SizedBox(height: 14),
            PremiumCard(
              accent: const Color(0xFF727272),
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _linha(
                    context,
                    Icons.track_changes,
                    conquistado ? 'Meta' : 'Como desbloquear',
                    item.meta,
                  ),
                  if (conquistado) ...[
                    const Divider(color: Colors.white24),
                    _linha(
                      context,
                      Icons.calendar_today_outlined,
                      'Conquistado em',
                      data == null
                          ? 'Data não registrada'
                          : '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}/${data.year}',
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linha(
    BuildContext context,
    IconData icone,
    String titulo,
    String valor,
  ) => Row(
    children: [
      Icon(icone, color: StriderUI.primary, size: 24),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 3),
            Text(valor),
          ],
        ),
      ),
    ],
  );
}
