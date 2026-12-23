import 'package:strider/l10n/texto_strider.dart';
import 'tela_amigos.dart';
import 'telas_social.dart' show TelaClan;
import '../ui/molduras_clan.dart';
import '../servico_feed.dart';
import 'package:flutter/material.dart';
import '../servico_competicao.dart';
import '../servico_social.dart';
import '../ui/card_corrida.dart';
import '../ui/strider_ui.dart';

class TelaRanking extends StatefulWidget {
  const TelaRanking({
    super.key,
    this.embedded = false,
    this.soClas = false,
    this.service,
  });
  final bool embedded, soClas;
  final ServicoCompeticao? service;
  @override
  State<TelaRanking> createState() => _TelaRankingState();
}

class _TelaRankingState extends State<TelaRanking> {
  late final _service = widget.service ?? ServicoCompeticao();
  String _scope = 'global', _period = 'month', _metric = 'distance';
  String? _error, _moreError;
  bool _loading = false, _loadingMore = false;
  int? _nextOffset;
  bool get _isClanRanking => widget.soClas;
  int _version = 0;
  Map<String, dynamic>? _data;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final version = ++_version;
    final isClanRanking = _isClanRanking;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = _moreError = null;
      _nextOffset = null;
    });
    try {
      final page = isClanRanking
          ? await _paginaClas(0)
          : await _service.ler('strider_ranking_by_activity', {
              'p_scope': _scope,
              'p_period': _period,
              'p_metric': _metric,
              'p_activity': 'all',
            });
      if (mounted && version == _version) {
        setState(() {
          _data = page;
          _nextOffset = isClanRanking
              ? (page['next_offset'] as num?)?.toInt()
              : null;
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

  Future<Map<String, dynamic>> _paginaClas(int offset) =>
      _service.ler('strider_clans_ranking_by_activity', {
        'p_period': _period,
        'p_metric': _metric,
        'p_activity': 'all',
        'p_offset': offset,
      });

  Future<void> _loadMoreClans() async {
    final offset = _nextOffset;
    if (!_isClanRanking || offset == null || _loading || _loadingMore) return;
    final version = _version;
    setState(() {
      _loadingMore = true;
      _moreError = null;
    });
    try {
      final page = await _paginaClas(offset);
      if (!mounted || version != _version) return;
      final atuais = (_data?['items'] as List? ?? []).cast<Map>();
      final ids = atuais.map((c) => c['id']).toSet();
      setState(() {
        _data = {
          'items': [
            ...atuais,
            for (final c in (page['items'] as List? ?? []).cast<Map>())
              if (ids.add(c['id'])) c,
          ],
        };
        _nextOffset = (page['next_offset'] as num?)?.toInt();
      });
    } catch (e) {
      if (mounted && version == _version) {
        setState(() => _moreError = ServicoSocial.erro(e));
      }
    } finally {
      if (mounted && version == _version) {
        setState(() => _loadingMore = false);
      }
    }
  }

  static const scopes = {
    'following': 'Seguindo',
    'global': 'Global',
    'pro': 'Exclusivo PRO',
  };
  static const periods = {
    'day': 'Diário',
    'week': 'Semanal',
    'month': 'Mensal',
    'all': 'Todos',
  };
  static const metrics = {
    'distance': 'Maior Distância',
    'time': 'Tempo ativo',
    'runs': 'Atividades',
  };

  Future<void> _filtrar() async {
    var period = _period, metric = _metric;
    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const TextoStrider(
                'Filtrar ranking',
                style: TextStyle(
                  fontFamily: StriderUI.font,
                  fontFeatures: [FontFeature.tabularFigures()],
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 24),
              const TextoStrider('Período'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: periods.entries
                    .map(
                      (e) => ChoiceChip(
                        label: TextoStrider(e.value),
                        selected: period == e.key,
                        onSelected: (_) => update(() => period = e.key),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 24),
              const TextoStrider('Métrica'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: metrics.entries
                    .map(
                      (e) => ChoiceChip(
                        label: TextoStrider(e.value),
                        selected: metric == e.key,
                        onSelected: (_) => update(() => metric = e.key),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const TextoStrider('Aplicar Filtros'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (applied == true && mounted) {
      setState(() {
        _period = period;
        _metric = metric;
      });
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final periodo = mensagemStrider(context, periods[_period]!);
    final metrica = mensagemStrider(context, metrics[_metric]!);
    final agoraEmBrasilia = DateTime.now().toUtc().subtract(
      const Duration(hours: 3),
    );
    final mes = _period == 'month'
        ? MaterialLocalizations.of(context).formatMonthYear(agoraEmBrasilia)
        : null;
    final items = (_data?['items'] as List? ?? []).cast<Map>();
    final me = _isClanRanking ? null : _data?['me'] as Map?;
    final canLoadMore = _isClanRanking && _nextOffset != null;
    return DefaultTabController(
      length: scopes.length,
      initialIndex: scopes.keys.toList().indexOf(_scope),
      child: Scaffold(
        appBar: widget.embedded
            ? null
            : AppBar(
                title: TextoStrider(
                  _isClanRanking ? 'Placar de clãs' : 'Ranking',
                ),
              ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_isClanRanking)
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 16, 18, 12),
                child: TextoStrider(
                  'CONQUISTE SEU LUGAR.',
                  style: TextStyle(
                    fontFamily: StriderUI.font,
                    fontFeatures: [FontFeature.tabularFigures()],
                    fontWeight: FontWeight.w700,
                    fontSize: 22,
                  ),
                ),
              ),
            if (!_isClanRanking)
              TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: StriderUI.activeText,
                indicatorWeight: 2,
                labelColor: StriderUI.activeText,
                unselectedLabelColor: Colors.white54,
                tabs: scopes.values
                    .map((v) => Tab(child: TextoStrider(v)))
                    .toList(),
                onTap: (i) {
                  setState(() => _scope = scopes.keys.elementAt(i));
                  _load();
                },
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _filtrar,
                    style: OutlinedButton.styleFrom(side: BorderSide.none),
                    icon: const Icon(
                      Icons.tune,
                      color: StriderUI.activeText,
                      size: 18,
                    ),
                    label: const TextoStrider('Filtrar'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (mes != null)
                          Text(
                            mes,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        Text(
                          '$periodo • $metrica',
                          style: const TextStyle(
                            fontSize: 12,
                            color: StriderUI.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              TextButton(
                onPressed: _load,
                child: Text('$_error Tentar novamente'),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView.builder(
                  key: ValueKey((_scope, _period, _metric)),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    18,
                    12,
                    18,
                    56 +
                        (widget.embedded
                            ? MediaQuery.paddingOf(context).bottom
                            : 0),
                  ),
                  itemCount: _loading || _error != null
                      ? 0
                      : items.isEmpty
                      ? 1
                      : items.length + (canLoadMore ? 2 : 1),
                  itemBuilder: (context, index) {
                    if (items.isEmpty) {
                      return PremiumCard(
                        borderColor: Colors.transparent,
                        child: Text(
                          _isClanRanking
                              ? mensagemStrider(
                                  context,
                                  'Ainda não há clãs no ranking.',
                                )
                              : _scope == 'pro'
                              ? mensagemStrider(
                                  context,
                                  'Atletas com PRO ativo aparecem aqui após sincronizar atividades elegíveis.',
                                )
                              : mensagemStrider(
                                  context,
                                  'Nenhuma atividade elegível neste período.',
                                ),
                          style: const TextStyle(color: Colors.white60),
                        ),
                      );
                    }
                    if (index == items.length && canLoadMore) {
                      return Column(
                        children: [
                          if (_moreError != null) Text(_moreError!),
                          TextButton(
                            onPressed: _loadingMore ? null : _loadMoreClans,
                            child: TextoStrider(
                              _loadingMore
                                  ? 'Carregando…'
                                  : 'Carregar mais clãs',
                            ),
                          ),
                        ],
                      );
                    }
                    if (index >= items.length) {
                      return const TextoStrider(
                        'Períodos no horário de Brasília. Contam atividades a pé elegíveis e sincronizadas.',
                        style: TextStyle(color: Colors.white38, fontSize: 10),
                      );
                    }
                    return _row(items[index]);
                  },
                ),
              ),
            ),
            if (!_loading &&
                _error == null &&
                me != null &&
                (me['position'] as num) > 10)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 42),
                  child: _row(me, pinned: true),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(Map p, {bool pinned = false}) {
    final position = (p['position'] as num).toInt();
    final medalha = StriderUI.corPodio(position);
    final corPosicao =
        medalha ?? (pinned ? StriderUI.activeText : StriderUI.secondary);
    final value = switch (_metric) {
      'time' => tempoFeed(p['seconds'] as num),
      'runs' => mensagemStrider(
        context,
        p['runs'] == 1 ? '1 atividade' : '{count} atividades',
        {'count': p['runs'] as num},
      ),
      _ => "${(p['km'] as num).toStringAsFixed(2)} km",
    };
    final nome = p['name'] as String;
    final id = p[_isClanRanking ? 'id' : 'user_id'] as String?;
    final clan = _isClanRanking ? Map<String, dynamic>.from(p) : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        borderColor: Colors.transparent,
        gradientColors: [
          for (final cor
              in position == 1
                  ? StriderUI.fundoPrimeiroLugar
                  : StriderUI.cardGradient.colors)
            Color.lerp(StriderUI.bg, cor, position == 1 ? .65 : .30)!,
        ],
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: id == null
              ? null
              : () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => clan == null
                        ? PerfilCorredor(id: id, service: ServicoFeed())
                        : TelaClan(clan: clan),
                  ),
                ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                SizedBox(
                  width: 38,
                  child: Column(
                    children: [
                      if (medalha != null)
                        Icon(
                          Icons.emoji_events_rounded,
                          color: medalha,
                          size: 22,
                        ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '#$position',
                          style: TextStyle(
                            fontFamily: StriderUI.font,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: corPosicao,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (clan != null)
                  AvatarClan(
                    clan: clan,
                    radius: 18,
                    cor: StriderUI.corMoldura(p['frame'] as String?),
                  )
                else
                  StriderAvatar(
                    avatar: p['avatar'] as String? ?? '🏃',
                    prestigio: (p['prestige'] as num?)?.toInt() ?? 0,
                    frameId: p['frame'] as String?,
                    radius: 18,
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pinned
                            ? "${mensagemStrider(context, 'Você')} · $nome"
                            : nome,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: medalha,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        value,
                        style: const TextStyle(
                          fontFamily: StriderUI.font,
                          fontFeatures: [FontFeature.tabularFigures()],
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
