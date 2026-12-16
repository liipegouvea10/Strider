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
  Widget corredor(BuildContext context, int side) {
    final p = Map<String, dynamic>.from(
      duelo[side == 0 ? 'creator_card' : 'opponent_card'] as Map? ?? {},
    );
    final user =
        duelo[side == 0 ? 'creator_id' : 'opponent_id'] ??
        (side == 1 ? duelo['invited_user'] : null);
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (winner == side)
            const Icon(
              Icons.workspace_premium,
              color: StriderUI.emphasis,
              size: 28,
            ),
          Tooltip(
            message: mensagemStrider(context, 'Histórico de Duelos'),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: user is! String
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => HistoricoDuelos(user: user),
                      ),
                    ),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: winner == side
                        ? StriderUI.emphasis
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: StriderAvatar(
                  avatar: p['avatar'] ?? '🏃',
                  frameId: p['frame'],
                  prestigio: (p['prestige'] as num?)?.toInt() ?? 0,
                  radius: compacto ? 22 : 38,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${duelo[side == 0 ? 'creator_name' : 'opponent_name'] ?? 'Vaga aberta'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: compacto ? 13 : 17,
            ),
          ),
          if (ladoDaConta == side)
            const TextoStrider(
              'Seu lado',
              style: TextStyle(color: StriderUI.activeText, fontSize: 11),
            ),
          if (p.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.military_tech,
                    size: 14,
                    color: StriderUI.primary,
                  ),
                  Flexible(
                    child: Text(
                      '${p['rank'] ?? 'Aspirante'}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: StriderUI.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Text(
            '${((duelo[side == 0 ? 'score_a' : 'score_b'] as num?) ?? 0).toStringAsFixed(2)} KM',
            style: TextStyle(
              fontFamily: StriderUI.font,
              fontFeatures: const [FontFeature.tabularFigures()],
              fontSize: compacto ? 19 : 26,
              fontWeight: FontWeight.w700,
              color: StriderUI.primary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      corredor(context, ladoDaConta == 1 ? 1 : 0),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          'VS',
          style: TextStyle(
            fontFamily: StriderUI.font,
            fontFeatures: [FontFeature.tabularFigures()],
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: StriderUI.emphasis,
          ),
        ),
      ),
      corredor(context, ladoDaConta == 1 ? 0 : 1),
    ],
  );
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
        border: Border.all(color: color.withValues(alpha: .5)),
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
    return Scaffold(
      appBar: AppBar(
        title: Text(finalizado ? 'Resultado do Duelo' : 'Acompanhar Duelo'),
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
                          style: const TextStyle(fontSize: 12),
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
                  PremiumCard(
                    child: Column(
                      children: [
                        TextoStrider(
                          'Comparativo do duelo',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        for (final field in [
                          'Distância Total',
                          'Ritmo Médio',
                          'Tempo em Movimento',
                          'Calorias',
                          'Total de Corridas',
                        ])
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Column(
                              children: [
                                Text(
                                  field,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    for (final i in [esquerda, direita])
                                      Expanded(
                                        child: Text(
                                          metricText(field, i, d, metrics),
                                          textAlign: TextAlign.center,
                                          style: StriderUI.number.copyWith(
                                            fontSize: 22,
                                            letterSpacing: 0,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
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
                  const TextoStrider(
                    'Atividades privadas permanecem ocultas. Dados históricos ausentes aparecem como —.',
                    style: TextStyle(fontSize: 11, color: Colors.white54),
                  ),
                  for (final r in (data!['runs'] as List))
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: PremiumCard(
                        padding: const EdgeInsets.all(12),
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${r['name']} • ${r['title']}'),
                          subtitle: Text(
                            '${dataDuelo(r['recorded_at'])} • ${(r['km'] as num).toStringAsFixed(2)} km • ${tempoFeed((r['seconds'] as num).toInt())} • ${paceFeed(r['km'], r['seconds'])}/km',
                          ),
                          trailing: r['post_id'] == null
                              ? null
                              : const Icon(Icons.chevron_right),
                          onTap: r['post_id'] == null
                              ? null
                              : () => abrirPublicacao(context, service, {
                                  'id': r['post_id'],
                                }),
                        ),
                      ),
                    ),
                  if ((data!['runs'] as List).isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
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
    'Ritmo Médio' => score > 0 ? '${paceFeed(score, seconds)}/km' : '—',
    'Tempo em Movimento' => tempoFeed(seconds),
    'Calorias' =>
      m['kcal'] == null ? '—' : '${(m['kcal'] as num).round()} kcal',
    _ => '${m['runs'] ?? 0}',
  };
}
