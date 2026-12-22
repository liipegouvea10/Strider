import '../ui/cores_strider.dart';
import 'package:strider/l10n/texto_strider.dart';
import '../ui/atalho_perfil_quadrado.dart';
import '../ui/cronometro_duelo.dart';
import '../ui/barra_comparativa_duelo.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../servico_feed.dart';
import '../servico_social.dart';
import '../ui/card_corrida.dart';
import '../ui/feedback_strider.dart';
import '../ui/strider_ui.dart';
import '../social/tela_criar_post.dart';
import '../social/duelo_deslizavel.dart';
import 'tela_feed.dart';

int? ladoDaContaNoDuelo(Map<String, dynamic> duelo, String? conta) {
  if (conta == null) return null;
  if (duelo['creator_id'] == conta) return 0;
  if ((duelo['opponent_id'] ?? duelo['invited_user']) == conta) return 1;
  return null;
}

Future<(int, int, int)> totaisHistoricoDuelos(
  ServicoFeed service,
  String user,
) async {
  final vistos = <String>{};
  int vitorias = 0, derrotas = 0, empates = 0;
  Map<String, dynamic>? ultimo;
  while (true) {
    final pagina = await service.pagina('strider_duel_history', {
      'p_user': user,
      'p_period': 'all',
      if (ultimo != null) 'p_before': ultimo['ends_at'],
      if (ultimo != null) 'p_before_id': ultimo['id'],
    });
    final lote = itensFeed(pagina);
    var novos = 0;
    for (final d in lote) {
      if (!vistos.add('${d['id']}')) continue;
      novos++;
      final lado =
          d['profile_side'] ??
          (d['creator_id'] == user
              ? 0
              : d['opponent_id'] == user
              ? 1
              : null);
      if (d['status'] == 'draw') {
        empates++;
      } else if (d['status'] == 'finished' && lado != null) {
        if (d['winner_side'] == lado) {
          vitorias++;
        } else {
          derrotas++;
        }
      }
    }
    if (lote.length < 50 || novos == 0) break;
    ultimo = lote.last;
  }
  return (vitorias, derrotas, empates);
}

class ResumoHistoricoDuelos extends StatefulWidget {
  const ResumoHistoricoDuelos({
    super.key,
    required this.user,
    this.service,
    this.mostrarTitulo = true,
  });
  final String user;
  final ServicoFeed? service;
  final bool mostrarTitulo;
  @override
  State<ResumoHistoricoDuelos> createState() => _ResumoHistoricoDuelosState();
}

class _ResumoHistoricoDuelosState extends State<ResumoHistoricoDuelos> {
  late Future<(int, int, int)> resumo;
  late ServicoFeed service;
  void carregar() {
    service = widget.service ?? ServicoFeed();
    resumo = totaisHistoricoDuelos(service, widget.user);
  }

  @override
  void initState() {
    super.initState();
    carregar();
  }

  @override
  void didUpdateWidget(covariant ResumoHistoricoDuelos oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user != widget.user || oldWidget.service != widget.service) {
      carregar();
    }
  }

  @override
  Widget build(BuildContext context) => ToqueStrider(
    onTap: !widget.mostrarTitulo
        ? null
        : () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  HistoricoDuelos(user: widget.user, service: service),
            ),
          ),
    child: PremiumCard(
      borderColor: Colors.transparent,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          if (widget.mostrarTitulo)
            const Row(
              children: [
                Icon(Icons.emoji_events_outlined, size: 18),
                SizedBox(width: 8),
                Expanded(child: TextoStrider('Resultados em duelos')),
                Icon(Icons.chevron_right, size: 18),
              ],
            ),
          if (widget.mostrarTitulo) const SizedBox(height: 12),
          FutureBuilder<(int, int, int)>(
            future: resumo,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const TextoStrider('Histórico indisponível no momento.');
              }
              if (!snapshot.hasData) return const LinearProgressIndicator();
              final dados = snapshot.data!;
              return Wrap(
                alignment: WrapAlignment.center,
                spacing: 18,
                runSpacing: 10,
                children: [
                  for (final m in [
                    (dados.$1, 'Vitórias', const Color(0xFF20D978)),
                    (dados.$2, 'Derrotas', const Color(0xFFFF7373)),
                    (dados.$3, 'Empates', Colors.white70),
                  ])
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${m.$1}',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: m.$3,
                          ),
                        ),
                        TextoStrider(
                          m.$2,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}

String modalidadeDuelo(dynamic period) =>
    const {
      'day': 'Diário',
      'weekend': 'Fim de semana',
      'week': 'Semanal',
      'month': 'Mensal',
    }[period] ??
    'Duelo';
String resultadoDuelo(Map<String, dynamic> d, {int? side}) =>
    d['status'] == 'draw'
    ? 'EMPATE'
    : side == null
    ? 'RESULTADO FINAL'
    : d['winner_side'] == side
    ? 'VITÓRIA'
    : 'DERROTA';
String dataDuelo(dynamic raw) {
  final d = DateTime.tryParse('$raw')?.toLocal();
  return d == null
      ? '—'
      : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

class ArenaDueloCard extends StatelessWidget {
  const ArenaDueloCard({
    super.key,
    required this.duelo,
    this.compacto = false,
    this.winner,
    this.ladoDaConta,
  });
  final Map<String, dynamic> duelo;
  final bool compacto;
  final int? winner;
  final int? ladoDaConta;
  bool _vaga(int lado) =>
      lado == 1 &&
      duelo['status'] == 'open' &&
      duelo['opponent_id'] == null &&
      duelo['opponent_clan'] == null &&
      duelo['invited_user'] == null;

  Map _ficha(int lado) =>
      duelo[lado == 0 ? 'creator_card' : 'opponent_card'] as Map? ?? {};

  Widget _avatar(int lado) {
    final ficha = _ficha(lado);
    final raio = compacto ? 22.0 : 38.0;
    final user =
        duelo[lado == 0 ? 'creator_id' : 'opponent_id'] ??
        (lado == 1 ? duelo['invited_user'] : null);
    final vaga = _vaga(lado);
    return Builder(
      builder: (context) {
        final foto = FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: EdgeInsets.all(raio * .27),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (vaga)
                  Container(
                    width: raio * 2,
                    height: raio * 2,
                    decoration: const BoxDecoration(
                      color: StriderUI.surfaceRaised,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.person_add_alt_1_outlined,
                      size: raio * .72,
                      color: StriderUI.secondary,
                    ),
                  )
                else
                  StriderAvatar(
                    avatar: ficha['avatar'] ?? '🏃',
                    frameId: ficha['frame'],
                    prestigio: (ficha['prestige'] as num?)?.toInt() ?? 0,
                    radius: raio,
                  ),
                if (winner == lado)
                  const Positioned(
                    right: -5,
                    bottom: -2,
                    child: CircleAvatar(
                      radius: 11,
                      backgroundColor: StriderUI.surfaceRaised,
                      child: Icon(
                        Icons.emoji_events,
                        size: 15,
                        color: Color(0xFFFFD77D),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
        if (user is! String) return foto;
        return Tooltip(
          message: mensagemStrider(context, 'Histórico de Duelos'),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => HistoricoDuelos(user: user),
              ),
            ),
            child: foto,
          ),
        );
      },
    );
  }

  Widget _nome(BuildContext context, int lado) => Text(
    (duelo[lado == 0 ? 'creator_name' : 'opponent_name'] as String?) ??
        mensagemStrider(
          context,
          _vaga(lado) ? 'Vaga aberta' : 'Corredor Strider',
        ),
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: TextStyle(fontWeight: FontWeight.w700, fontSize: compacto ? 13 : 17),
  );

  @override
  Widget build(BuildContext context) {
    final esquerda = ladoDaConta == 1 ? 1 : 0;
    TableRow linha(Widget Function(int) celula, {Widget? centro}) => TableRow(
      children: [
        celula(esquerda),
        centro ?? const SizedBox.shrink(),
        celula(1 - esquerda),
      ],
    );

    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: {
        0: const FlexColumnWidth(),
        1: FixedColumnWidth(compacto ? 30 : 42),
        2: const FlexColumnWidth(),
      },
      children: [
        linha(
          _avatar,
          centro: Center(
            child: Text(
              'VS',
              style: StriderUI.number.copyWith(
                fontSize: compacto ? 15 : 19,
                color: StriderUI.secondary,
              ),
            ),
          ),
        ),
        linha((lado) => _nome(context, lado)),
        if (ladoDaConta != null && duelo['status'] != 'open')
          linha(
            (lado) => Padding(
              padding: const EdgeInsets.only(top: 4),
              child: TextoStrider(
                ladoDaConta == lado ? 'Você' : 'Adversário',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ladoDaConta == lado
                      ? StriderUI.activeText
                      : StriderUI.secondary,
                  fontSize: 11,
                ),
              ),
            ),
          ),
        if (_ficha(0).isNotEmpty || _ficha(1).isNotEmpty)
          linha((lado) {
            final ficha = _ficha(lado);
            if (ficha.isEmpty || _vaga(lado)) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: TextoStrider(
                (ficha['rank'] as String?) ?? 'Aspirante',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: StriderUI.secondary,
                ),
              ),
            );
          }),
        if (duelo['status'] != 'open')
          linha((lado) {
            final km = duelo[lado == 0 ? 'score_a' : 'score_b'] as num? ?? 0;
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${km.toStringAsFixed(2)} KM',
                  style: StriderUI.number.copyWith(
                    fontSize: compacto ? 19 : 25,
                    color: StriderUI.primary,
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}

class AcessoHistoricoDuelos extends StatelessWidget {
  const AcessoHistoricoDuelos({
    super.key,
    required this.user,
    this.service,
    this.centralizado = true,
    this.compacto = false,
    this.visualPerfil = false,
  });
  final bool centralizado, compacto;
  final bool visualPerfil;
  final String user;
  final ServicoFeed? service;
  @override
  Widget build(BuildContext context) {
    void abrir() => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => HistoricoDuelos(user: user, service: service),
      ),
    );
    if (compacto) {
      return AtalhoPerfilQuadrado(
        icone: Icons.bolt_outlined,
        titulo: 'Histórico de Duelos',
        visualPerfil: visualPerfil,
        cor: StriderUI.primary,
        onTap: abrir,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: BotaoRelevo(
        onTap: abrir,
        child: centralizado
            ? const Row(
                children: [
                  SizedBox(width: 20),
                  Expanded(
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.emoji_events_outlined,
                            color: StriderUI.emphasis,
                            size: 21,
                          ),
                          SizedBox(width: 10),
                          Flexible(
                            child: TextoStrider(
                              'Histórico de Duelos',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 20),
                ],
              )
            : const Row(
                children: [
                  Icon(
                    Icons.emoji_events_outlined,
                    color: StriderUI.emphasis,
                    size: 21,
                  ),
                  SizedBox(width: 10),
                  Expanded(child: TextoStrider('Histórico de Duelos')),
                  Icon(Icons.chevron_right, size: 20),
                ],
              ),
      ),
    );
  }
}

class HistoricoDuelos extends StatefulWidget {
  const HistoricoDuelos({super.key, required this.user, this.service});
  final String user;
  final ServicoFeed? service;
  @override
  State<HistoricoDuelos> createState() => _HistoricoDuelosState();
}

class _HistoricoDuelosState extends State<HistoricoDuelos> {
  late final service = widget.service ?? ServicoFeed();
  final items = <Map<String, dynamic>>[];
  final ocultos = <String>{};
  bool get proprio => service.owner == widget.user;
  String period = 'all';
  bool busy = false, more = false;
  String? error;
  int generation = 0, total = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool next = false}) async {
    final version = ++generation;
    setState(() {
      busy = true;
      error = null;
      if (!next) {
        items.clear();
        more = false;
      }
    });
    try {
      final p = await service.pagina('strider_duel_history', {
        'p_user': widget.user,
        'p_period': period,
        if (next && items.isNotEmpty) 'p_before': items.last['ends_at'],
        if (next && items.isNotEmpty) 'p_before_id': items.last['id'],
      });
      if (!mounted || version != generation) return;
      final rows = (p['items'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final locais = proprio
          ? await duelosOcultosNesteAparelho(widget.user)
          : const <String>{};
      if (!mounted || version != generation) return;
      setState(() {
        ocultos.addAll(locais);
        items.addAll(rows);
        total = (p['total'] as num).toInt();
        more = rows.length == 50;
      });
    } catch (e) {
      if (mounted && version == generation) {
        setState(() => error = ServicoSocial.erro(e));
      }
    } finally {
      if (mounted && version == generation) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visiveis = items.where((d) => !ocultos.contains(d['id']));
    return Scaffold(
      appBar: AppBar(title: const TextoStrider('Histórico de Duelos')),
      body: RefreshIndicator(
        onRefresh: () => load(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final e in const {
                    'all': 'Todos',
                    'day': 'Diário',
                    'weekend': 'Fim de semana',
                    'week': 'Semanal',
                    'month': 'Mensal',
                  }.entries)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(e.value),
                        selected: period == e.key,
                        onSelected: (_) {
                          setState(() => period = e.key);
                          load();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ResumoHistoricoDuelos(
              user: widget.user,
              service: service,
              mostrarTitulo: false,
            ),
            const SizedBox(height: 12),
            Text(
              '$total duelos concluídos',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              TextButton(
                onPressed: () => load(),
                child: Text('$error · Tentar novamente'),
              ),
            if (!busy && error == null && visiveis.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: TextoStrider('Nenhum duelo concluído neste filtro.'),
              ),
            for (final d in visiveis)
              Padding(
                key: ValueKey(d['id']),
                padding: const EdgeInsets.only(top: 12),
                child: DueloDeslizavel(
                  duelo: d,
                  conta: proprio ? widget.user : null,
                  service: service,
                  onExcluido: () =>
                      setState(() => ocultos.add(d['id'] as String)),
                  child: ToqueStrider(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => AcompanharDuelo(
                          id: d['id'],
                          focusUser: widget.user,
                          focusSide: d["profile_side"] as int?,
                          service: service,
                        ),
                      ),
                    ),
                    child: PremiumCard(
                      borderColor: Colors.transparent,
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${modalidadeDuelo(d['period'])} • ${dataDuelo(d['ends_at'])}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                              _ResultadoBadge(
                                d: d,
                                side:
                                    d['profile_side'] as int? ??
                                    (d['creator_id'] == widget.user
                                        ? 0
                                        : d['opponent_id'] == widget.user
                                        ? 1
                                        : null),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ArenaDueloCard(duelo: d, compacto: true),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (more)
              TextButton(
                onPressed: busy ? null : () => load(next: true),
                child: const TextoStrider('Carregar mais'),
              ),
          ],
        ),
      ),
    );
  }
}

class _ResultadoBadge extends StatelessWidget {
  const _ResultadoBadge({required this.d, this.side});
  final Map<String, dynamic> d;
  final int? side;
  @override
  Widget build(BuildContext context) {
    final text = resultadoDuelo(d, side: side);
    final color = switch (text) {
      'VITÓRIA' => verdeStrider,
      'DERROTA' => Colors.redAccent,
      'EMPATE' => Colors.white,
      _ => StriderUI.emphasis,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class AcompanharDuelo extends StatefulWidget {
  const AcompanharDuelo({
    super.key,
    required this.id,
    this.focusUser,
    this.focusSide,
    this.service,
  });
  final String id;
  final String? focusUser;
  final int? focusSide;
  final ServicoFeed? service;
  @override
  State<AcompanharDuelo> createState() => _AcompanharDueloState();
}

class _AcompanharDueloState extends State<AcompanharDuelo> {
  late final service = widget.service ?? ServicoFeed();
  Map<String, dynamic>? data;
  String? error;
  Timer? timer;
  bool fetching = false;
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 20), (_) => load());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    if (fetching) return;
    fetching = true;
    try {
      var r = await service.pagina('strider_duel_progress', {
        'p_id': widget.id,
      });
      final d = r['duel'] as Map;
      final now = DateTime.tryParse(r['server_now'] as String? ?? '');
      if (d['status'] == 'active' &&
          now != null &&
          !DateTime.parse(d['ends_at']).isAfter(now)) {
        await service.chamar('strider_finalize_duel', {'p_id': widget.id});
        r = await service.pagina('strider_duel_progress', {'p_id': widget.id});
      }
      if (mounted) {
        setState(() {
          data = r;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = ServicoSocial.erro(e));
    } finally {
      fetching = false;
    }
  }

  Future<void> finalizar() async {
    try {
      await service.chamar('strider_finalize_duel', {'p_id': widget.id});
      await load();
    } catch (e) {
      if (mounted) setState(() => error = ServicoSocial.erro(e));
    }
  }

  bool sharing = false;
  Future<void> share(Map<String, dynamic> d) async {
    if (sharing) return;
    sharing = true;
    try {
      await _share(d);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    } finally {
      sharing = false;
    }
  }

  Future<void> _share(Map<String, dynamic> d) async {
    final text =
        '${d['creator_name']} ${((d['score_a'] as num?) ?? 0).toStringAsFixed(2)} km × ${((d['score_b'] as num?) ?? 0).toStringAsFixed(2)} km ${d['opponent_name']}\n${modalidadeDuelo(d['period'])} • ${dataDuelo(d['ends_at'])}\nStrider';
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.dynamic_feed),
              title: const TextoStrider('Publicar no Feed'),
              onTap: () => Navigator.pop(ctx, 'feed'),
            ),
            ListTile(
              leading: const Icon(Icons.ios_share),
              title: const TextoStrider('Compartilhar nas redes'),
              onTap: () => Navigator.pop(ctx, 'share'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'feed') {
      final p = await service.pagina('strider_social_profile', {
        'p_id': service.owner,
      });
      if (mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) =>
                TelaCriarPost(service: service, perfil: p, textoInicial: text),
          ),
        );
      }
    }
    if (action == 'share' && mounted) {
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = data == null
        ? null
        : Map<String, dynamic>.from(data!['duel'] as Map);
    final finalizado = d != null && ['finished', 'draw'].contains(d['status']);
    final ladoCadastrado = data?['viewer_side'];
    final ladoDaConta = d == null
        ? null
        : ladoCadastrado == 0 || ladoCadastrado == 1
        ? (ladoCadastrado as num).toInt()
        : ladoDaContaNoDuelo(d, service.owner);
    final side = d == null
        ? null
        : widget.focusUser == null
        ? ladoDaConta
        : widget.focusSide ?? ladoDaContaNoDuelo(d, widget.focusUser);
    final esquerda = ladoDaConta == 1 ? 1 : 0;
    final direita = 1 - esquerda;
    final metrics = (data?['metrics'] as List? ?? [])
        .map((v) => Map<String, dynamic>.from(v as Map))
        .toList();
    final corridas = (data?['runs'] as List? ?? const []).cast<Map>();
    return Scaffold(
      appBar: AppBar(
        title: TextoStrider(
          finalizado ? 'Resultado do Duelo' : 'Acompanhar Duelo',
        ),
      ),
      body: d == null
          ? Center(
              child: error == null
                  ? const CircularProgressIndicator()
                  : TextButton(
                      onPressed: load,
                      child: Text('$error · Tentar novamente'),
                    ),
            )
          : RefreshIndicator(
              onRefresh: load,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (error != null)
                    TextButton(
                      onPressed: load,
                      child: Text('$error · Tentar novamente'),
                    ),
                  CronometroDuelo(
                    endsAt: d['ends_at'],
                    status: d['status'],
                    serverNow: data!['server_now'] as String?,
                    onExpired: finalizar,
                  ),
                  PremiumCard(
                    borderColor: Colors.transparent,
                    accent: finalizado ? StriderUI.emphasis : StriderUI.primary,
                    child: Column(
                      children: [
                        if (finalizado)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: SurgirStrider(
                              child: Text(
                                resultadoDuelo(d, side: side),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: StriderUI.font,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  color: d['status'] == 'draw'
                                      ? StriderUI.emphasis
                                      : side == d['winner_side']
                                      ? StriderUI.primary
                                      : side == null
                                      ? StriderUI.emphasis
                                      : Colors.redAccent,
                                ),
                              ),
                            ),
                          ),
                        ArenaDueloCard(
                          duelo: d,
                          winner: finalizado ? d['winner_side'] as int? : null,
                          ladoDaConta: ladoDaConta,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '${modalidadeDuelo(d['period'])} • ${dataDuelo(d['starts_at'])} – ${dataDuelo(d['ends_at'])}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: StriderUI.secondary,
                          ),
                        ),
                        if (!finalizado) ...[
                          const SizedBox(height: 12),
                          BarraComparativaDuelo(
                            distanciaEsquerda:
                                d[esquerda == 0 ? 'score_a' : 'score_b']
                                    as num? ??
                                0,
                            distanciaDireita:
                                d[direita == 0 ? 'score_a' : 'score_b']
                                    as num? ??
                                0,
                            nomeEsquerda:
                                '${d[esquerda == 0 ? 'creator_name' : 'opponent_name'] ?? '—'}',
                            nomeDireita:
                                '${d[direita == 0 ? 'creator_name' : 'opponent_name'] ?? '—'}',
                            participante: ladoDaConta != null,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _ComparativoDuelo(
                    duelo: d,
                    metrics: metrics,
                    esquerda: esquerda,
                    participante: ladoDaConta != null,
                  ),
                  if (finalizado)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: FilledButton.icon(
                        onPressed: () => share(d),
                        icon: const Icon(Icons.ios_share),
                        label: const TextoStrider('Compartilhar Resultado'),
                      ),
                    ),
                  const SizedBox(height: 16),
                  TextoStrider(
                    'Corridas contabilizadas',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  const TextoStrider(
                    'Apenas corridas visíveis aparecem aqui.',
                    style: TextStyle(fontSize: 12, color: StriderUI.secondary),
                  ),
                  for (final corrida in corridas)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: _CorridaDoDuelo(
                        corrida: corrida,
                        onTap: corrida['post_id'] == null
                            ? null
                            : () => abrirPublicacao(context, service, {
                                'id': corrida['post_id'],
                              }),
                      ),
                    ),
                  if (corridas.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: TextoStrider(
                        'Nenhuma corrida visível neste duelo.',
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _ComparativoDuelo extends StatelessWidget {
  const _ComparativoDuelo({
    required this.duelo,
    required this.metrics,
    required this.esquerda,
    required this.participante,
  });

  final Map<String, dynamic> duelo;
  final List<Map<String, dynamic>> metrics;
  final int esquerda;
  final bool participante;

  @override
  Widget build(BuildContext context) => PremiumCard(
    borderColor: Colors.transparent,
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextoStrider(
          'Comparativo do duelo',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: const {
            0: FlexColumnWidth(1.25),
            1: FlexColumnWidth(),
            2: FlexColumnWidth(),
          },
          border: const TableBorder(
            horizontalInside: BorderSide(
              color: StriderUI.dividerSuave,
              width: .65,
            ),
          ),
          children: [
            TableRow(
              children: [
                const SizedBox.shrink(),
                for (final label
                    in participante
                        ? ['Você', 'Adversário']
                        : ['Lado esquerdo', 'Lado direito'])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextoStrider(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        color: label == 'Você'
                            ? StriderUI.activeText
                            : StriderUI.secondary,
                      ),
                    ),
                  ),
              ],
            ),
            for (final (campo, rotulo) in const [
              ('Distância Total', 'Distância'),
              ('Ritmo Médio', 'Ritmo médio'),
              ('Tempo em Movimento', 'Tempo em movimento'),
              ('Calorias', 'Calorias'),
              ('Total de Corridas', 'Corridas'),
            ])
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 12, 8, 12),
                    child: TextoStrider(
                      rotulo,
                      style: const TextStyle(
                        fontSize: 12,
                        color: StriderUI.secondary,
                      ),
                    ),
                  ),
                  for (final lado in [esquerda, 1 - esquerda])
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 7,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          metricText(campo, lado, duelo, metrics),
                          style: StriderUI.number.copyWith(fontSize: 16),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ],
    ),
  );
}

class _CorridaDoDuelo extends StatelessWidget {
  const _CorridaDoDuelo({required this.corrida, required this.onTap});
  final Map corrida;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final km = corrida['km'] as num?;
    final duracao = corrida['seconds'] as num?;
    final titulo = corrida['title'] as String?;
    return PremiumCard(
      borderColor: Colors.transparent,
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo?.trim().isNotEmpty == true
                          ? titulo!
                          : mensagemStrider(context, 'Corrida'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${corrida['name'] ?? '—'} · ${dataDuelo(corrida['recorded_at'])}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: StriderUI.secondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        Text(km == null ? '—' : '${km.toStringAsFixed(2)} km'),
                        Text(duracao == null ? '—' : tempoFeed(duracao)),
                        Text(
                          km == null ||
                                  km <= 0 ||
                                  duracao == null ||
                                  duracao <= 0
                              ? '—'
                              : '${paceFeed(km, duracao)}/km',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right, size: 20),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String metricText(
  String field,
  int side,
  Map<String, dynamic> d,
  List<Map<String, dynamic>> metrics,
) {
  final score = (d[side == 0 ? 'score_a' : 'score_b'] as num?) ?? 0;
  final m = metrics.where((r) => r['side'] == side).firstOrNull ?? {};
  final complete = ((m['km'] as num?)?.toDouble() ?? -1) - score.toDouble();
  if (field == 'Distância Total') return '${score.toStringAsFixed(2)} km';
  if (complete.abs() > .001) return '—';
  final seconds = (m['seconds'] as num?)?.toInt() ?? 0;
  return switch (field) {
    'Ritmo Médio' =>
      score > 0 && seconds > 0 ? '${paceFeed(score, seconds)}/km' : '—',
    'Tempo em Movimento' => tempoFeed(seconds),
    'Calorias' =>
      m['kcal'] == null ? '—' : '${(m['kcal'] as num).round()} kcal',
    _ => '${m['runs'] ?? 0}',
  };
}
