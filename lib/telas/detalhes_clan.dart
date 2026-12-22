import 'package:strider/l10n/texto_strider.dart';
import '../social/menu_moderacao.dart';
import '../social/termos_strider.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../servico_feed.dart';
import '../servico_social.dart';
import '../social/desafiar_corredor.dart';
import '../ui/strider_ui.dart';
import '../ui/lotacao_clan.dart';
import '../ui/molduras_clan.dart';
import '../ui/moldura_premium.dart';
import '../ui/feedback_strider.dart';
import 'tela_amigos.dart';
import 'telas_social.dart';

List<Map<String, dynamic>> _rows(dynamic value) => (value as List? ?? [])
    .map((v) => Map<String, dynamic>.from(v as Map))
    .toList();

typedef _LeituraChat = ({DateTime data, String id});

class DetalhesClan extends StatefulWidget {
  const DetalhesClan({super.key, required this.clan, this.service});
  final Map<String, dynamic> clan;
  final ServicoFeed? service;
  @override
  State<DetalhesClan> createState() => _DetalhesClanState();
}

class _DetalhesClanState extends State<DetalhesClan> {
  late final rede = widget.service ?? ServicoFeed();
  Map<String, dynamic> stats = {}, center = {};
  List<Map<String, dynamic>> ranking = [], members = [];
  String period = 'week', tab = 'Placar';
  bool busy = false, loading = true, checked = false;
  String? error;
  int generation = 0;
  int _revisaoChat = 0, _naoLidas = 0;
  _LeituraChat? _ultimaLeitura;
  Future<SharedPreferences>? _preferenciasChat;
  Future<void> _salvarLeitura = Future.value();
  late final AppLifecycleListener _cicloChat;
  String get _chaveLeitura => 'strider.clan_chat_read.${rede.owner}.$id';
  Timer? debounce;
  Timer? storyClock, _avisoMoldura;
  EstiloMoldura? _molduraConquistada;
  StreamSubscription<void>? events;
  String get id => widget.clan['id'] as String;
  bool get joined => widget.clan['joined'] == true;
  bool get owner => rede.owner != null && widget.clan['owner_id'] == rede.owner;
  bool get manager => widget.clan['can_manage'] == true || owner;
  @override
  void initState() {
    super.initState();
    _cicloChat = AppLifecycleListener(onResume: _atualizarNaoLidas);
    load();
    events = rede.observarClan(id).listen((_) {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 250), () {
        unawaited(_atualizarNaoLidas());
        unawaited(load(atualizarChat: false));
      });
    });
    storyClock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && members.any((m) => m['story_expires_at'] != null)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    events?.cancel();
    debounce?.cancel();
    storyClock?.cancel();
    _avisoMoldura?.cancel();
    _cicloChat.dispose();
    super.dispose();
  }

  Future<void> load({bool atualizarChat = true}) async {
    final version = ++generation, account = rede.owner;
    final periodo = period;
    if (!mounted) return;
    setState(() => loading = true);
    try {
      final c = await rede.pagina('strider_public_clan', {'p_clan': id});
      final r = _rows(
        await rede.chamar('strider_clan_ranking', {
          'p_clan': id,
          'p_period': periodo,
        }),
      );
      final all = periodo == 'all'
          ? r
          : _rows(
              await rede.chamar('strider_clan_ranking', {
                'p_clan': id,
                'p_period': 'all',
              }),
            );
      final s = await rede.pagina('strider_clan_stats', {'p_clan': id});
      final central = c['joined'] == true
          ? await rede.pagina('strider_clan_center', {'p_clan': id})
          : <String, dynamic>{};
      if (mounted && version == generation && rede.owner == account) {
        _avisarConquistaMoldura(s['frame_km']);
        setState(() {
          widget.clan.addAll(c);
          ranking = r;
          members = all;
          stats = s;
          center = central;
          checked = true;
          error = null;
        });
        if (atualizarChat) unawaited(_atualizarNaoLidas());
      }
    } catch (e) {
      if (mounted && version == generation) {
        setState(() => error = ServicoSocial.erro(e));
      }
    } finally {
      if (mounted && version == generation) setState(() => loading = false);
    }
  }

  void _avisarConquistaMoldura(Object? total) {
    final anterior = stats['frame_km'];
    if (anterior is! num || total is! num) return;
    final conquista = moldurasClan
        .where((m) => anterior < m.km! && total >= m.km!)
        .lastOrNull;
    if (conquista == null) return;
    _avisoMoldura?.cancel();
    _molduraConquistada = conquista;
    _avisoMoldura = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _molduraConquistada = null);
    });
  }

  Future<void> _abrirMolduras(num km) async {
    final podeEquipar = manager && checked;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => ColecaoMoldurasClan(
        clan: widget.clan,
        km: km,
        onEquipar: podeEquipar ? _equiparMoldura : null,
      ),
    );
  }

  Future<void> _equiparMoldura(String? frameId) async {
    await rede.chamar('strider_equip_clan_frame', {
      'p_clan': id,
      'p_frame': frameId,
    });
    if (mounted) {
      // Ignore a snapshot that began before the write finished.
      setState(() => widget.clan['equipped_clan_frame'] = frameId);
      unawaited(load());
    }
  }

  Future<SharedPreferences> _carregarPreferenciasChat() =>
      _preferenciasChat ??= SharedPreferences.getInstance();

  Future<void> _atualizarNaoLidas() async {
    final revisao = ++_revisaoChat;
    if (!joined || rede.owner == null) return;
    try {
      await _lerUltimaLeitura();
      if (!mounted || revisao != _revisaoChat || !joined) return;
      final leitura = _ultimaLeitura;
      final total = await rede.contarMensagensNaoLidasClan(
        id,
        lidaEm: leitura?.data,
        ultimaMensagem: leitura?.id,
      );
      if (mounted && revisao == _revisaoChat && joined && _naoLidas != total) {
        setState(() => _naoLidas = total);
      }
    } catch (_) {
      // Uma falha de conexão mantém o último contador conhecido.
    }
  }

  Future<void> _lerUltimaLeitura() async {
    if (_ultimaLeitura != null) return;
    final prefs = await _carregarPreferenciasChat();
    final partes = prefs.getString(_chaveLeitura)?.split('|');
    if (_ultimaLeitura == null && partes?.length == 2) {
      final data = DateTime.tryParse(partes!.first);
      if (data != null) _ultimaLeitura = (data: data, id: partes.last);
    }
  }

  Future<void> _marcarChatLido(DateTime data, String mensagem) async {
    try {
      await _lerUltimaLeitura();
    } catch (_) {
      // A leitura ainda pode ser registrada em memória.
    }
    final leitura = (data: data, id: mensagem);
    final anterior = _ultimaLeitura;
    if (!mounted || !joined || rede.owner == null) return;
    if (anterior != null &&
        (leitura.data.isBefore(anterior.data) ||
            (leitura.data.isAtSameMomentAs(anterior.data) &&
                leitura.id.compareTo(anterior.id) <= 0))) {
      return;
    }
    _ultimaLeitura = leitura;
    setState(() => _naoLidas = 0);
    final chave = _chaveLeitura;
    _salvarLeitura = _salvarLeitura.then((_) async {
      try {
        final prefs = await _carregarPreferenciasChat();
        await prefs.setString(
          chave,
          '${leitura.data.toUtc().toIso8601String()}|${leitura.id}',
        );
      } catch (_) {
        // A leitura continua válida em memória durante esta sessão.
      }
    });
    unawaited(_atualizarNaoLidas());
  }

  void profile(String user) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => PerfilCorredor(id: user, service: rede),
    ),
  );
  Future<void> command(String fn, Map<String, dynamic> params) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await rede.chamar(fn, params);
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> leave() async {
    final conta = rede.owner;
    if (conta == null || !joined || !checked || busy) return;
    final nome = widget.clan['name'] as String? ?? 'Clã';
    final candidatos = owner
        ? members
              .where((m) => m['user_id'] != conta && m['role'] != 'owner')
              .toList()
        : const <Map<String, dynamic>>[];
    final transferir = candidatos.isNotEmpty;
    String? sucessor;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, atualizar) => AlertDialog(
          title: const TextoStrider('Sair do Clã'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                mensagemStrider(
                  c,
                  'Deseja sair de {clan}? Suas corridas continuam no seu histórico.',
                  {'clan': nome},
                ),
              ),
              if (transferir) ...[
                const SizedBox(height: 16),
                const TextoStrider(
                  'Escolha quem vai assumir a liderança do clã.',
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: mensagemStrider(c, 'Novo líder'),
                  ),
                  items: [
                    for (final pessoa in candidatos)
                      DropdownMenuItem(
                        value: pessoa['user_id'] as String,
                        child: Text(
                          pessoa['name'] as String,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (id) => atualizar(() => sucessor = id),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const TextoStrider('Cancelar'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
              onPressed: transferir && sucessor == null
                  ? null
                  : () => Navigator.pop(c, true),
              child: TextoStrider(
                transferir ? 'Transferir e sair' : 'Sair do Clã',
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true ||
        !mounted ||
        busy ||
        !joined ||
        rede.owner != conta) {
      return;
    }
    setState(() => busy = true);
    try {
      await rede.chamar('strider_leave_clan', {
        'p_clan': id,
        'p_successor': sucessor,
        'p_expected_user': conta,
      });
      if (!mounted) return;
      ++generation;
      widget.clan['joined'] = false;
      widget.clan['can_manage'] = false;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: TextoStrider(ServicoSocial.erro(e))));
      await load();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool _podeRemover(Map<String, dynamic> membro) =>
      checked &&
      joined &&
      manager &&
      membro['user_id'] != rede.owner &&
      membro['role'] != 'owner' &&
      (owner || membro['role'] == 'member');

  Future<void> _removerMembro(Map<String, dynamic> membro) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const TextoStrider('Remover membro'),
        content: Text(
          mensagemStrider(c, 'Remover {name} de {clan}?', {
            'name': membro['name'] as String,
            'clan': widget.clan['name'] as String? ?? 'Clã',
          }),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const TextoStrider('Cancelar'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(c, true),
            child: const TextoStrider('Remover membro'),
          ),
        ],
      ),
    );
    if (!mounted || confirmado != true || !_podeRemover(membro)) return;
    await command('strider_manage_member', {
      'p_clan': id,
      'p_user': membro['user_id'],
      'p_action': 'remove',
    });
  }

  Future<void> challenge(Map<String, dynamic> m) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final allowed = await rede.pagina('strider_clan_challenge_check', {
        'p_clan': id,
        'p_target': m['user_id'],
      });
      if (!mounted) return;
      if (allowed['allowed'] != true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: TextoStrider(
              'Você atingiu o limite de duelos simultâneos do seu plano. Encerre um duelo ou conheça os planos PRO.',
            ),
          ),
        );
      } else {
        await desafiarCorredor(
          context,
          id: m['user_id'],
          nome: m['name'],
          service: rede,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> storyOrProfile(Map<String, dynamic> m) async {
    final expires = DateTime.tryParse(m['story_expires_at']?.toString() ?? '');
    if (expires == null || !expires.isAfter(DateTime.now())) {
      profile(m['user_id']);
      return;
    }
    try {
      final hub = await ServicoSocial.instance.hub();
      final stories = _rows(
        hub['stories'],
      ).where((s) => s['owner_id'] == m['user_id']).toList();
      if (!mounted) return;
      if (stories.isEmpty) {
        profile(m['user_id']);
      } else {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => TelaStory(stories: stories)),
        );
      }
    } catch (_) {
      if (mounted) profile(m['user_id']);
    }
  }

  Future<void> menu(String action) async {
    if (action == 'leave') return leave();
    if (action == 'edit') {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => TelaClanForm(clan: widget.clan),
        ),
      );
      if (mounted) await load();
    } else if (action == 'invite') {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => TelaAmigos(
            escopo: 'following',
            tipoConvite: 'clan',
            alvoConvite: id,
            service: rede,
          ),
        ),
      );
      if (mounted) await load();
    }
  }

  Widget memberRow(
    Map<String, dynamic> m,
    int position, {
    bool roster = false,
  }) {
    final km = m['km'] as num? ?? 0;
    final classificado = !roster && km > 0;
    final medalha = classificado ? StriderUI.corPodio(position + 1) : null;
    final podeRemover = roster && _podeRemover(m);
    final podeAlterarCargo =
        roster &&
        checked &&
        joined &&
        owner &&
        m['role'] != 'owner' &&
        m['user_id'] != rede.owner;
    final expires = DateTime.tryParse(m['story_expires_at']?.toString() ?? '');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PremiumCard(
        padding: const EdgeInsets.all(12),
        accent: medalha ?? StriderUI.primary,
        gradientColors: medalha != null && position == 0
            ? StriderUI.fundoPrimeiroLugar
            : null,
        child: InkWell(
          onTap: () => profile(m['user_id']),
          borderRadius: BorderRadius.circular(12),
          child: Column(
            children: [
              Row(
                children: [
                  if (!roster) ...[
                    SizedBox(
                      width: 30,
                      child: Column(
                        children: [
                          if (medalha != null)
                            Icon(
                              Icons.emoji_events_rounded,
                              color: medalha,
                              size: 21,
                            ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              classificado ? '#${position + 1}' : '—',
                              style: StriderUI.number.copyWith(
                                fontSize: 12,
                                color: medalha ?? StriderUI.secondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  ToqueStrider(
                    onTap: () => storyOrProfile(m),
                    child: StriderAvatar(
                      avatar: m['avatar'] ?? '🏃',
                      frameId: m['frame'],
                      prestigio: (m['prestige'] as num?)?.toInt() ?? 0,
                      story: expires?.isAfter(DateTime.now()) ?? false,
                      radius: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => profile(m['user_id']),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m['name'] ?? 'Corredor',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: medalha,
                            ),
                          ),
                          Text(
                            m['rank'] ?? '—',
                            style: const TextStyle(
                              color: Color(0xFFC8C8C8),
                              fontSize: 11,
                            ),
                          ),
                          if (roster)
                            Text(
                              m['role'] == 'owner'
                                  ? '♛ Líder'
                                  : m['role'] == 'manager'
                                  ? 'Co-gestor'
                                  : 'Membro',
                              style: TextStyle(
                                fontSize: 11,
                                color: m['role'] == 'owner'
                                    ? StriderUI.emphasis
                                    : Colors.white60,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (!roster && joined && m['user_id'] != rede.owner)
                    IconButton(
                      tooltip: 'Desafiar para Duelo',
                      onPressed: busy ? null : () => challenge(m),
                      icon: const Icon(Icons.bolt, color: StriderUI.emphasis),
                    ),
                  if (podeAlterarCargo || podeRemover)
                    PopupMenuButton<String>(
                      tooltip: mensagemStrider(context, 'Ações de {name}', {
                        'name': m['name'] as String,
                      }),
                      enabled: !busy,
                      onSelected: (acao) async {
                        if (acao == 'remove') {
                          await _removerMembro(m);
                        } else {
                          await command('strider_manage_member', {
                            'p_clan': id,
                            'p_user': m['user_id'],
                            'p_action': acao,
                          });
                        }
                      },
                      itemBuilder: (_) => [
                        if (podeAlterarCargo)
                          PopupMenuItem(
                            value: m['role'] == 'manager'
                                ? 'demote'
                                : 'promote',
                            child: TextoStrider(
                              m['role'] == 'manager'
                                  ? 'Remover cargo'
                                  : 'Promover a co-gestor',
                            ),
                          ),
                        if (podeRemover)
                          const PopupMenuItem(
                            value: 'remove',
                            child: TextoStrider(
                              'Remover membro',
                              style: TextStyle(color: Colors.redAccent),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${km.toStringAsFixed(1)} km',
                    style: StriderUI.number.copyWith(fontSize: 16),
                  ),
                  Text(
                    '${m['runs'] ?? 0} corridas · ${tempoAtivo(m['seconds'] as num? ?? 0)}',
                    style: const TextStyle(fontSize: 10, color: Colors.white60),
                  ),
                  Text(
                    paceTexto(m['pace'] as num?),
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> openChat() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: StriderUI.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: FractionallySizedBox(
          heightFactor: .84,
          child: Column(
            children: [
              TextoStrider(
                'Chat do Clã',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ChatClan(
                  clan: id,
                  service: rede,
                  onProfile: profile,
                  onLido: _marcarChatLido,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted) unawaited(_atualizarNaoLidas());
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.clan, full = LotacaoClan.fromMap(c).cheio;
    final regiao = [
      c['neighborhood'],
      c['city'],
    ].whereType<String>().where((texto) => texto.isNotEmpty).join(', ');
    final descricao = c['description'] as String? ?? '';
    final pending =
        _rows(center['requests']).length +
        _rows(center['invites']).where((i) => i['status'] == 'pending').length;
    return Scaffold(
      appBar: AppBar(
        title: Text(c['name'] ?? 'Clã'),
        actions: [
          if (joined)
            IconButton(
              tooltip: 'Central do Clã',
              icon: Badge(
                isLabelVisible: pending > 0,
                backgroundColor: StriderUI.primary,
                child: const Icon(Icons.notifications_outlined),
              ),
              onPressed: () =>
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => CentralClan(
                        clan: c,
                        service: rede,
                        onProfile: profile,
                      ),
                    ),
                  ).then((_) {
                    if (mounted) load();
                  }),
            ),
          if (joined)
            IconButton(
              tooltip: 'Chat do Clã',
              onPressed: openChat,
              icon: Badge(
                isLabelVisible: _naoLidas > 0,
                backgroundColor: StriderUI.primary,
                textColor: const Color(0xFF000000),
                label: Text('$_naoLidas'),
                child: const Icon(Icons.chat_bubble_outline),
              ),
            ),
          IconButton(
            tooltip: 'Compartilhar Clã',
            onPressed: !checked || full
                ? null
                : () => compartilharConvite(context, clan: id),
            icon: const Icon(Icons.ios_share),
          ),
          if (joined || manager)
            PopupMenuButton<String>(
              tooltip: 'Opções do clã',
              enabled: !busy,
              onSelected: menu,
              itemBuilder: (_) => [
                if (manager)
                  const PopupMenuItem(
                    value: 'edit',
                    child: TextoStrider('Editar Clã'),
                  ),
                if (manager)
                  PopupMenuItem(
                    value: 'invite',
                    enabled: checked && !full,
                    child: const TextoStrider('Convidar conexão'),
                  ),
                if (joined)
                  PopupMenuItem(
                    enabled: checked,
                    value: 'leave',
                    child: const TextoStrider(
                      'Sair do Clã',
                      style: TextStyle(color: Colors.redAccent),
                    ),
                  ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: load,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  PremiumCard(
                    child: Row(
                      children: [
                        if (molduraEquipadaClan(c) != null)
                          Padding(
                            padding: const EdgeInsets.all(4),
                            child: AvatarClan(
                              clan: c,
                              radius: 34,
                              animada: true,
                            ),
                          )
                        else
                          DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFBBBBBB),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: AvatarClan(clan: c, radius: 34),
                            ),
                          ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c['name'] ?? 'Clã',
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineSmall,
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: StriderUI.surfaceRaised,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: StriderUI.dividerSuave,
                                    width: .65,
                                  ),
                                ),
                                child: Text(
                                  LotacaoClan.fromMap(c).texto,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: full
                                        ? StriderUI.emphasis
                                        : const Color(0xFFC8C8C8),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const FaIcon(
                                    FontAwesomeIcons.crown,
                                    size: 18,
                                    color: StriderUI.emphasis,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      'Liderança: ${c['owner_name'] ?? '—'}',
                                      style: const TextStyle(fontSize: 12),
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
                  if (regiao.isNotEmpty || descricao.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    if (regiao.isNotEmpty)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.location_on_outlined,
                          color: StriderUI.activeText,
                        ),
                        title: Text(regiao),
                      ),
                    if (descricao.isNotEmpty) Text(descricao),
                  ],
                  if (stats['frame_km'] case final num km) ...[
                    const SizedBox(height: 16),
                    ProgressoMoldurasClan(
                      clan: c,
                      km: km,
                      conquistada: _molduraConquistada,
                      onAbrir: () => _abrirMolduras(km),
                    ),
                  ],
                  if (full) const AvisoClanLotado(),
                  if (!joined) ...[
                    const SizedBox(height: 12),
                    if (c['invite_pending'] == true) ...[
                      FilledButton(
                        onPressed: busy || !checked || full
                            ? null
                            : () => command('strider_respond_clan_invite', {
                                'p_clan': id,
                                'p_accept': true,
                              }),
                        child: const TextoStrider('Aceitar convite'),
                      ),
                      OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => command('strider_respond_clan_invite', {
                                'p_clan': id,
                                'p_accept': false,
                              }),
                        child: const TextoStrider('Recusar convite'),
                      ),
                    ] else
                      FilledButton(
                        onPressed:
                            busy ||
                                !checked ||
                                full ||
                                c['request_status'] == 'pending'
                            ? null
                            : () => command('strider_request_clan', {
                                'p_clan': id,
                              }),
                        child: Text(
                          full
                              ? 'Grupo Lotado (Sem Vagas)'
                              : c['request_status'] == 'pending'
                              ? '✓ Solicitação Enviada'
                              : 'Solicitar Entrada',
                        ),
                      ),
                  ],
                  const SizedBox(height: 16),
                  EstatisticasClan(
                    stats: stats,
                    wins: c['duel_wins'],
                    nome: c['name'] as String? ?? 'Clã',
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      for (final label in ['Placar', 'Membros'])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: BotaoRelevo(
                              ativo: tab == label,
                              onTap: () => setState(() => tab = label),
                              child: Text(
                                label,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (error != null)
                    TextButton(
                      onPressed: load,
                      child: Text('$error · Tentar novamente'),
                    ),
                  if (loading) const LinearProgressIndicator(),
                  if (tab == 'Placar')
                    PremiumCard(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final p in {
                                'day': 'Diário',
                                'week': 'Semanal',
                                'month': 'Mensal',
                                'all': 'Total',
                              }.entries)
                                ChoiceChip(
                                  showCheckmark: false,
                                  shape: const StadiumBorder(),
                                  selectedColor: StriderUI.selectedSurface,
                                  labelPadding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  label: TextoStrider(
                                    p.value,
                                    style: TextStyle(
                                      fontFamily: StriderUI.font,
                                      fontSize: 11,
                                      color: period == p.key
                                          ? StriderUI.activeText
                                          : Colors.white,
                                    ),
                                  ),
                                  selected: period == p.key,
                                  onSelected: (_) {
                                    setState(() => period = p.key);
                                    load();
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const TextoStrider(
                            'Classificação por distância · horário de Brasília',
                            style: TextStyle(
                              color: Colors.white60,
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (final e in ranking.asMap().entries)
                            memberRow(e.value, e.key),
                        ],
                      ),
                    )
                  else ...[
                    LotacaoClanTexto(clan: c),
                    const SizedBox(height: 12),
                    for (final e in members.asMap().entries)
                      memberRow(e.value, e.key, roster: true),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EstatisticasClan extends StatelessWidget {
  const EstatisticasClan({
    super.key,
    required this.stats,
    required this.wins,
    required this.nome,
  });

  final Map<String, dynamic> stats;
  final dynamic wins;
  final String nome;

  @override
  Widget build(BuildContext context) {
    final resumo = _ResumoEstatisticasClan(stats: stats, wins: wins);
    return ToqueStrider(
      radius: 24,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              _TelaEstatisticasClan(nome: nome, stats: stats, wins: wins),
        ),
      ),
      child: PremiumCard(
        accent: const Color(0xFFBDBDBD),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextoStrider(
              'Estatísticas do Clã',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            resumo,
            const SizedBox(height: 8),
            const Divider(color: StriderUI.divider),
            const SizedBox(height: 4),
            const TextoStrider(
              'Toque para ver os detalhes',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFFD8D8D8), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

String _kmClan(dynamic valor) =>
    valor is num ? '${valor.toStringAsFixed(1)} km' : '—';

class _ResumoEstatisticasClan extends StatelessWidget {
  const _ResumoEstatisticasClan({required this.stats, required this.wins});

  final Map<String, dynamic> stats;
  final dynamic wins;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) => Wrap(
      spacing: 8,
      runSpacing: 12,
      children: [
        for (final metrica in [
          (_kmClan(stats['km_total']), 'Total de km'),
          ('${stats['runs'] ?? '—'}', 'Corridas'),
          (paceTexto(stats['pace'] as num?), 'Ritmo médio'),
          ('${wins ?? '—'}', 'Duelos vencidos'),
        ])
          SizedBox(
            width: (box.maxWidth - 8) / 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  metrica.$2,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                Text(
                  metrica.$1,
                  style: StriderUI.number.copyWith(fontSize: 26),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _TelaEstatisticasClan extends StatelessWidget {
  const _TelaEstatisticasClan({
    required this.nome,
    required this.stats,
    required this.wins,
  });

  final String nome;
  final Map<String, dynamic> stats;
  final dynamic wins;

  @override
  Widget build(BuildContext context) {
    final medias = [
      ('Média de km por corrida', _kmClan(stats['km_per_run'])),
      ('Média de km por integrante', _kmClan(stats['km_per_member'])),
      (
        'Tempo acumulado',
        stats['seconds'] is num ? tempoAtivo(stats['seconds']) : '—',
      ),
      ('Melhor ritmo do clã', paceTexto(stats['best_pace'] as num?)),
    ];
    return Scaffold(
      appBar: AppBar(title: const TextoStrider('Estatísticas do Clã')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        children: [
          Text(nome, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          PremiumCard(
            child: _ResumoEstatisticasClan(stats: stats, wins: wins),
          ),
          const SizedBox(height: 16),
          PremiumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextoStrider(
                  'Médias detalhadas',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                for (final (index, metrica) in medias.indexed) ...[
                  if (index > 0) const Divider(color: StriderUI.divider),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(child: TextoStrider(metrica.$1)),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            metrica.$2,
                            textAlign: TextAlign.end,
                            style: StriderUI.number.copyWith(fontSize: 21),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _eventText(Map m) => switch (m['kind']) {
  'member_joined' => 'Entrou no clã.',
  'invite_accepted' => 'Aceitou um convite e entrou no clã.',
  'run_finished' =>
    'Concluiu uma corrida de ${(m['km'] as num? ?? 0).toStringAsFixed(2)} km.',
  'duel_started' =>
    'Iniciou um duelo com ${m['opponent_name'] ?? 'outro integrante'}.',
  _ => m['body']?.toString() ?? '',
};

class CentralClan extends StatefulWidget {
  const CentralClan({
    super.key,
    required this.clan,
    required this.service,
    required this.onProfile,
  });
  final Map<String, dynamic> clan;
  final ServicoFeed service;
  final ValueChanged<String> onProfile;
  @override
  State<CentralClan> createState() => _CentralClanState();
}

class _CentralClanState extends State<CentralClan> {
  Map<String, dynamic> data = {};
  StreamSubscription<void>? events;
  Timer? debounce;
  bool busy = false;
  String? error;
  String filter = 'Todas';
  int version = 0;
  @override
  void initState() {
    super.initState();
    load();
    events = widget.service.observarClan(widget.clan['id']).listen((_) {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 250), load);
    });
  }

  @override
  void dispose() {
    events?.cancel();
    debounce?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    final n = ++version;
    try {
      final d = await widget.service.pagina('strider_clan_center', {
        'p_clan': widget.clan['id'],
      });
      if (mounted && n == version) {
        setState(() {
          data = d;
          error = null;
        });
      }
    } catch (e) {
      if (mounted && n == version) {
        setState(() {
          data = {};
          error = ServicoSocial.erro(e);
        });
      }
    }
  }

  Future<void> review(String id, bool accept) async {
    if (busy || data['can_review'] != true) return;
    setState(() => busy = true);
    try {
      await widget.service.chamar('strider_review_clan_request', {
        'p_request': id,
        'p_accept': accept,
      });
      await load();
    } catch (e) {
      if (mounted) setState(() => error = ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget person(Map m, String user, {Widget? subtitle}) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: StriderAvatar(
      avatar: m['avatar'] ?? '🏃',
      frameId: m['frame'],
      prestigio: m['prestige'] ?? 0,
      radius: 20,
    ),
    title: Text(
      m['name'] ?? 'Corredor',
      style: const TextStyle(fontWeight: FontWeight.w700),
    ),
    subtitle: subtitle,
    onTap: () => widget.onProfile(user),
  );
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Scaffold(
      appBar: AppBar(
        title: const TextoStrider('Central do Clã'),
        bottom: const TabBar(
          isScrollable: true,
          tabs: [
            Tab(text: 'Atividades do Grupo'),
            Tab(text: 'Solicitações Recebidas'),
            Tab(text: 'Convites Enviados'),
          ],
        ),
      ),
      body: Column(
        children: [
          if (error != null)
            TextButton(
              onPressed: load,
              child: Text('$error · Tentar novamente'),
            ),
          Expanded(
            child: TabBarView(
              children: [
                ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final f in [
                          'Todas',
                          'Entradas',
                          'Corridas',
                          'Duelos',
                        ])
                          ChoiceChip(
                            label: TextoStrider(f),
                            selected: filter == f,
                            onSelected: (_) => setState(() => filter = f),
                          ),
                      ],
                    ),
                    if (_rows(data['events']).isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: TextoStrider('Nenhuma atividade recente.'),
                      ),
                    for (final m in _rows(data['events']).where(
                      (e) =>
                          filter == 'Todas' ||
                          filter == 'Entradas' &&
                              [
                                'member_joined',
                                'invite_accepted',
                              ].contains(e['kind']) ||
                          filter == 'Corridas' && e['kind'] == 'run_finished' ||
                          filter == 'Duelos' && e['kind'] == 'duel_started',
                    ))
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: PremiumCard(
                          padding: const EdgeInsets.all(12),
                          child: person(
                            m,
                            m['sender_id'],
                            subtitle: Text(
                              '${_eventText(m)}\n${dataCurta(m['created_at'])}',
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      'Solicitações Recebidas (${_rows(data['requests']).length})',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (_rows(data['requests']).isEmpty)
                      const TextoStrider('Nenhuma solicitação pendente.'),
                    for (final m in _rows(data['requests']))
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: PremiumCard(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              person(m, m['user_id']),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton(
                                      onPressed:
                                          busy ||
                                              data['can_review'] != true ||
                                              data['full'] == true ||
                                              LotacaoClan.fromMap(
                                                widget.clan,
                                              ).cheio
                                          ? null
                                          : () => review(m['id'], true),
                                      child: const TextoStrider('Aceitar'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed:
                                          busy || data['can_review'] != true
                                          ? null
                                          : () => review(m['id'], false),
                                      child: const TextoStrider('Recusar'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (_rows(data['invites']).isEmpty)
                      const TextoStrider('Nenhum convite enviado.'),
                    for (final m in _rows(data['invites']))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: PremiumCard(
                          padding: const EdgeInsets.all(12),
                          child: person(
                            m,
                            m['recipient'],
                            subtitle: Text(
                              m['status'] == 'accepted'
                                  ? 'Aceito (Entrou no clã)'
                                  : m['status'] == 'declined'
                                  ? 'Recusado'
                                  : 'Aguardando resposta',
                            ),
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
  );
}

class ChatClan extends StatefulWidget {
  const ChatClan({
    super.key,
    required this.clan,
    required this.service,
    required this.onProfile,
    this.onLido,
  });
  final String clan;
  final ServicoFeed service;
  final ValueChanged<String> onProfile;
  final void Function(DateTime data, String mensagem)? onLido;
  @override
  State<ChatClan> createState() => _ChatClanState();
}

class _ChatClanState extends State<ChatClan> {
  final text = TextEditingController();
  final scroll = ScrollController();
  List<Map<String, dynamic>> messages = [];
  String messageId = const Uuid().v4();
  bool busy = false, more = true, loading = false;
  String? error;
  StreamSubscription<void>? events;
  Timer? debounce;
  int version = 0;
  @override
  void initState() {
    super.initState();
    load();
    events = widget.service.observarClan(widget.clan).listen((_) {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 150), load);
    });
  }

  @override
  void dispose() {
    events?.cancel();
    debounce?.cancel();
    text.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> load({bool older = false}) async {
    if (older && loading) return;
    final n = ++version;
    setState(() => loading = true);
    final first = messages.isEmpty ? null : messages.first;
    try {
      final p = await widget.service.pagina('strider_clan_chat', {
        'p_clan': widget.clan,
        if (older && first != null) 'p_before': first['created_at'],
        if (older && first != null) 'p_before_id': first['id'],
      });
      if (mounted && n == version) {
        final incoming = _rows(p['items']);
        setState(() {
          messages = older ? [...incoming, ...messages] : incoming;
          more = incoming.length == 50;
          error = null;
        });
        if (!older) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || n != version) return;
            if (scroll.hasClients) {
              scroll.jumpTo(scroll.position.maxScrollExtent);
            }
            final ultima = incoming.lastOrNull;
            final id = ultima?['id'];
            final data = DateTime.tryParse(
              ultima?['created_at'] as String? ?? '',
            );
            if (id is String && data != null) {
              widget.onLido?.call(data, id);
            }
          });
        }
      }
    } catch (e) {
      if (mounted && n == version) {
        setState(() {
          messages = [];
          error = ServicoSocial.erro(e);
        });
      }
    } finally {
      if (mounted && n == version) setState(() => loading = false);
    }
  }

  Future<void> send() async {
    if (busy || text.text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      if (!await aceitarTermosComunidade(context, widget.service.owner) ||
          !mounted) {
        return;
      }
      await widget.service.chamar('strider_clan_send_message', {
        'p_clan': widget.clan,
        'p_body': text.text.trim(),
        'p_id': messageId,
      });
      if (!mounted) return;
      text.clear();
      messageId = const Uuid().v4();
      await load();
    } catch (e) {
      if (mounted) setState(() => error = ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final memberMessages = messages.where((m) => m['kind'] == 'message');
    return Column(
      children: [
        if (error != null)
          TextButton(onPressed: load, child: Text('$error · Tentar novamente')),
        if (loading) const LinearProgressIndicator(),
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              if (more && messages.isNotEmpty)
                TextButton(
                  onPressed: loading ? null : () => load(older: true),
                  child: const TextoStrider('Carregar anteriores'),
                ),
              if (memberMessages.isEmpty && !loading && !more)
                const TextoStrider(
                  'Ainda não há mensagens. Comece a conversa!',
                ),
              for (final m in memberMessages)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PremiumCard(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: () => widget.onProfile(m['sender_id']),
                          child: StriderAvatar(
                            avatar: m['avatar'] ?? '🏃',
                            frameId: m['frame'],
                            prestigio: m['prestige'] ?? 0,
                            radius: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m['name'] ?? 'Corredor',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                m['body'] ?? '',
                                style: const TextStyle(fontSize: 12),
                              ),
                              Text(
                                dataCurta(m['created_at']),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.white60,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (widget.service.owner != null &&
                            m['sender_id'] is String &&
                            m['sender_id'] != widget.service.owner)
                          MenuModeracao(
                            service: widget.service,
                            tipo: 'clan_message',
                            id: m['id'],
                            autor: m['sender_id'],
                            rotulo: 'mensagem',
                            aoBloquear: () => unawaited(load()),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: text,
                    enabled: !busy,
                    maxLength: 2000,
                    minLines: 1,
                    maxLines: 4,
                    onChanged: (_) {
                      messageId = const Uuid().v4();
                      setState(() {});
                    },
                    decoration: const InputDecoration(
                      hintText: 'Mensagem para o clã...',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Enviar mensagem',
                  onPressed: busy || text.text.trim().isEmpty ? null : send,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
