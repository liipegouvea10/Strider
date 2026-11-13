import '../ui/midias_atividade.dart';
import '../ui/prateleira_apostador.dart';
import 'dart:async';
import 'package:uuid/uuid.dart';
import '../modelos/progressao_corrida.dart';
import '../ui/painel_patente.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../servico_armazenamento.dart';
import '../servico_social.dart';
import '../convites_strider.dart';
import '../modelos/modelo_trofeu.dart';
import '../ui/strider_ui.dart';
import '../ui/strider_bottom_bar.dart';
import '../ui/arena_convites_card.dart';
import '../ui/configuracoes_conta.dart';
import '../servico_conta.dart';
import 'tela_molduras.dart';
import 'tela_dados_fisicos.dart';
import '../modelos/dados_fisicos.dart';
import 'tela_store.dart';
import 'tela_feed.dart';
import 'tela_amigos.dart';
import 'tela_publicar_corrida.dart';
import 'tela_ranking.dart';
import 'tela_conquistas.dart';
import 'tela_planos.dart';
import '../servico_competicao.dart';
import '../ui/banner_pro.dart';
import '../ui/loja_destaque.dart';
import '../ui/prateleira_trofeus.dart';
import 'telas_social.dart';
import 'tela_gps.dart';
import 'tela_login.dart';
import 'tela_boas_vindas.dart';

class TelaDashboard extends StatefulWidget {
  const TelaDashboard({super.key});
  @override
  State<TelaDashboard> createState() => _TelaDashboardState();
}

class _TelaDashboardState extends State<TelaDashboard>
    with WidgetsBindingObserver {
  final _social = ServicoSocial.instance;
  Map<String, dynamic>? _dados;
  List<Map<String, dynamic>> _corridas = [],
      _clans = [],
      _stories = [],
      _duels = [];
  int _aba = 0;
  PlanoStrider? _plano;
  String _arenaFiltro = 'open';
  bool _loading = true, _refreshing = false, _active = true;
  bool _excluindoConta = false;
  bool _prestigiando = false;
  String? _error;
  Timer? _clock;
  int _tick = 0;
  late String _conta;
  StreamSubscription<AuthState>? _auth;
  RealtimeChannel? _community;
  bool get _guest => _conta == 'visitante';
  @override
  void initState() {
    super.initState();
    _conta = ServicoArmazenamento.contaAtual;
    if (_guest) _plano = const PlanoStrider();
    WidgetsBinding.instance.addObserver(this);
    ServicoArmazenamento.estadoSync.addListener(_sync);
    ConvitesStrider.pendente.addListener(_convite);
    _auth = Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      if (mounted &&
          !_excluindoConta &&
          ServicoArmazenamento.contaAtual != _conta) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const TelaBoasVindas()),
          (_) => false,
        );
      }
    });
    if (!_guest) {
      _community = _social.client.channel('strider-community-$_conta');
      for (final table in [
        'strider_duels',
        'strider_clans',
        'strider_clan_members',
        'strider_media',
      ]) {
        _community!.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: table,
          callback: (_) {
            if (mounted && _active) _refresh();
          },
        );
      }
      _community!.subscribe();
    }
    _refresh();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_active || !mounted) return;
      _tick++;
      if (_tick % 30 == 0) _refresh();
      if (_stories.isNotEmpty) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _convite());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active) _refresh();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _auth?.cancel();
    _community?.unsubscribe();
    ServicoArmazenamento.estadoSync.removeListener(_sync);
    ConvitesStrider.pendente.removeListener(_convite);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _sync() {
    if (mounted && !ServicoArmazenamento.estadoSync.value.sincronizando) {
      _local();
    }
  }

  Future<void> _local() async {
    try {
      final d = await ServicoArmazenamento.carregarDados();
      final r = await ServicoArmazenamento.carregarCorridas();
      if (mounted &&
          !_excluindoConta &&
          ServicoArmazenamento.contaAtual == _conta) {
        setState(() {
          _dados = d;
          _corridas = r;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Não foi possível carregar seus dados. Tente novamente.';
        });
      }
    }
  }

  Future<void> _refresh() async {
    if (_refreshing || _excluindoConta) return;
    _refreshing = true;
    await _local();
    unawaited(_carregarPlano());
    try {
      if (!_guest) {
        await ServicoArmazenamento.sincronizar();
        final hub = await _social.hub();
        final duels = await _social.lista('strider_duel_list');
        if (mounted &&
            !_excluindoConta &&
            ServicoArmazenamento.contaAtual == _conta) {
          setState(() {
            _clans = (hub['clans'] as List)
                .map((v) => Map<String, dynamic>.from(v as Map))
                .toList();
            _stories = (hub['stories'] as List)
                .map((v) => Map<String, dynamic>.from(v as Map))
                .toList();
            _duels = duels;
            _error = null;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error =
              'Comunidade indisponível no momento. Puxe para atualizar.',
        );
      }
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _ativarPrestigio() async {
    if (_prestigiando || _excluindoConta || !_contaObrigatoria()) return;
    final account = _conta;
    setState(() => _prestigiando = true);
    try {
      await ServicoArmazenamento.sincronizar();
      final dados = await ServicoArmazenamento.carregarDados();
      if (!mounted || ServicoArmazenamento.contaAtual != account) return;
      final progressao = ProgressaoCorrida.fromMap(dados);
      if (!progressao.podePrestigiar) {
        _toast(
          'Complete 1.000 km nesta jornada para ativar o próximo prestígio.',
        );
        return;
      }
      final aceita = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('Ativar Prestígio ${progressao.prestigio + 1}?'),
          content: const Text(
            'A quilometragem da jornada e sua patente recomeçam do zero. Seus quilômetros de carreira, corridas, moedas, troféus e molduras serão preservados. Você receberá uma nova estrela no avatar.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('CANCELAR'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('ATIVAR'),
            ),
          ],
        ),
      );
      if (aceita != true ||
          !mounted ||
          ServicoArmazenamento.contaAtual != account) {
        return;
      }
      await _social.client.rpc(
        'strider_activate_prestige',
        params: {
          'p_request': const Uuid().v4(),
          'p_expected': progressao.prestigio,
        },
      );
      await ServicoArmazenamento.sincronizar();
      await _local();
      await _refresh();
      if (mounted && ServicoArmazenamento.contaAtual == account) {
        _toast(
          progressao.prestigio == 4
              ? 'Prestígio 5! Moldura Imortal liberada no inventário.'
              : 'Prestígio ativado! Uma nova jornada começa.',
        );
      }
    } catch (e) {
      if (mounted && ServicoArmazenamento.contaAtual == account) {
        _toast(
          'Não foi possível confirmar o prestígio. Atualize o perfil e tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _prestigiando = false);
    }
  }

  void _toast(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  bool _contaObrigatoria() {
    if (!_guest) return true;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TelaLogin()),
    );
    return false;
  }

  Future<void> _convite() async {
    final uri = ConvitesStrider.pendente.value;
    if (uri == null || !mounted) return;
    if (!_contaObrigatoria()) return;
    ConvitesStrider.pendente.value = null;
    final id = uri.pathSegments.isEmpty ? '' : uri.pathSegments.first;
    if (!RegExp(r'^[a-fA-F0-9-]{36}$').hasMatch(id)) {
      _toast('Convite inválido.');
      return;
    }
    if (uri.host == 'duel') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => TelaDuelo(id: id)),
      );
    } else {
      try {
        final h = await _social.hub();
        final c = (h['clans'] as List).where((c) => c['id'] == id).toList();
        if (c.isEmpty) throw StateError('Clã não encontrado.');
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                TelaClan(clan: Map<String, dynamic>.from(c.first as Map)),
          ),
        );
      } catch (e) {
        _toast(ServicoSocial.erro(e));
      }
    }
    _refresh();
  }

  List<Map<String, dynamic>> get _ativas => _stories
      .where(
        (s) =>
            DateTime.parse(s['expires_at'] as String).isAfter(DateTime.now()),
      )
      .toList();
  bool _temStory(String? id) => _ativas.any((s) => s['owner_id'] == id);
  Future<void> _gps() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const TelaGps()),
    );
    if (!mounted) return;
    _refresh();
    if (result?['idCorrida'] != null &&
        result?['atividadeEditada'] != true &&
        !_guest) {
      await Navigator.push(
        context,
        MaterialPageRoute<bool>(
          builder: (_) =>
              TelaPublicarCorrida(runId: result!['idCorrida'] as String),
        ),
      );
    }
  }

  Future<void> _excluirConta() async {
    if (_guest || _excluindoConta) return;
    setState(() => _excluindoConta = true);
    try {
      await ServicoConta(_social.client).excluirPermanentemente();
      ConvitesStrider.pendente.value = null;
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const TelaBoasVindas()),
        (_) => false,
      );
    } finally {
      if (mounted) setState(() => _excluindoConta = false);
    }
  }

  Future<void> _editar() async {
    if (_dados == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TelaEditarPerfil(dados: _dados!)),
    );
    _refresh();
  }

  Future<void> _novaEquipe() async {
    if (!_contaObrigatoria()) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TelaClanForm()),
    );
    _refresh();
  }

  Future<void> _novoDuelo() async {
    if (!_contaObrigatoria()) return;
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => TelaCriarDuelo(clans: _clans)),
    );
    if (mounted && id != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => TelaDuelo(id: id)),
      );
    }
    _refresh();
  }

  Future<void> _convidarAmigo(BuildContext origin) async {
    final abertos = _duels.where(
      (d) =>
          d['creator_id'] == _social.uid &&
          d['status'] == 'open' &&
          DateTime.parse(d['ends_at'] as String).isAfter(DateTime.now()),
    );
    if (abertos.isNotEmpty) {
      final duelo = abertos.first;
      await compartilharConvite(
        origin,
        duel: duelo['id'] as String,
        stake: (duelo['stake'] as num?)?.toInt(),
      );
      return;
    }
    final box = origin.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        text:
            'Vem correr comigo no Strider! 🏃⚡ Abra o app e entre na Arena. '
            'Vamos transformar quilômetros em um desafio?',
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _dados;
    return PopScope(
      canPop: !_excluindoConta,
      child: AbsorbPointer(
        absorbing: _excluindoConta,
        child: Scaffold(
          appBar: AppBar(
            title: const Row(
              children: [
                EmblemaStrider(size: 30),
                SizedBox(width: 12),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'STRIDER',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                        fontSize: 17,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              if (d != null)
                TextButton.icon(
                  onPressed: _loja,
                  icon: const Icon(
                    Icons.toll,
                    color: StriderUI.amber,
                    size: 18,
                  ),
                  label: Text(
                    '${d['moedas']}',
                    style: const TextStyle(
                      color: StriderUI.amber,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              if (_aba == 0) IconeLojaDestaque(onPressed: _abrirStore),
              IconButton(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh, size: 20),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(28),
              child: ValueListenableBuilder<EstadoSincronizacao>(
                valueListenable: ServicoArmazenamento.estadoSync,
                builder: (context, s, _) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _guest
                        ? 'Visitante · salvo neste aparelho'
                        : s.sincronizando
                        ? 'Sincronizando…'
                        : s.rejeitados > 0
                        ? 'Há operações para revisão'
                        : s.aviso != null
                        ? 'Offline · salvo neste aparelho'
                        : s.pendentes > 0
                        ? '${s.pendentes} envios pendentes'
                        : 'Dados sincronizados',
                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                  ),
                ),
              ),
            ),
          ),
          body: _aba == 1 && !_guest
              ? const TelaFeed(embedded: true)
              : _aba == 3 && !_guest
              ? const TelaRanking(embedded: true)
              : _loading
              ? const Center(child: CircularProgressIndicator())
              : d == null
              ? Center(
                  child: TextButton(
                    onPressed: _refresh,
                    child: Text(_error ?? 'Tentar novamente'),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 112),
                    children: [
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: StriderUI.amber,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ...switch (_aba) {
                        0 => _home(d),
                        4 => _grupos(),
                        2 => _arena(),
                        _ => _perfil(d),
                      },
                    ],
                  ),
                ),
          floatingActionButton: StriderBotaoCorrida(onPressed: _gps),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerDocked,
          bottomNavigationBar: StriderBottomBar(
            selectedIndex: _aba,
            onDestinationSelected: (i) {
              if (_guest && (i == 1 || i == 3)) {
                _contaObrigatoria();
                return;
              }
              setState(() => _aba = i);
            },
          ),
        ),
      ),
    );
  }

  void _abrirFeed() {
    if (!_contaObrigatoria()) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const TelaFeed()),
    );
  }

  Future<void> _carregarPlano() async {
    if (_guest) return;
    try {
      final plano = await ServicoCompeticao().plano();
      if (mounted && ServicoArmazenamento.contaAtual == _conta) {
        setState(() => _plano = plano);
      }
    } catch (_) {
      /* Falha no plano não bloqueia histórico, corrida ou comunidade. */
    }
  }

  Future<void> _abrirPlanos() async {
    if (!_contaObrigatoria()) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const TelaPlanos()),
    );
    if (mounted) {
      await _carregarPlano();
      _refresh();
    }
  }

  void _abrirAmigos() {
    if (!_contaObrigatoria()) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const TelaAmigos()),
    );
  }

  List<Widget> _home(Map<String, dynamic> d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = today.subtract(Duration(days: now.weekday - 1));
    final semana = _corridas
        .where(
          (r) =>
              (r['atividade'] as Map?)?['activity_type'] != 'cycle' &&
              !DateTime.parse(r['data'] as String).isBefore(start),
        )
        .toList();
    final km = semana.fold<double>(
      0,
      (a, r) => a + (r['distanciaKm'] as num).toDouble(),
    );
    final seconds = semana.fold<int>(
      0,
      (a, r) => a + (r['segundosTotais'] as int),
    );
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: OutlinedButton.icon(
          onPressed: _abrirFeed,
          icon: const Icon(Icons.dynamic_feed_outlined),
          label: const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Text('FEED DE CORRIDAS'),
          ),
        ),
      ),
      Row(
        children: [
          GestureDetector(
            onTap: _editar,
            child: StriderAvatar(
              avatar: d['avatar'] as String,
              prestigio: (d['prestigio'] as num?)?.toInt() ?? 0,
              frameId: d['molduraEquipada'] as String?,
              frame: StriderUI.corMoldura(d['molduraEquipada'] as String?),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'PRONTO PARA IR ALÉM?',
                  style: TextStyle(
                    fontSize: 9,
                    color: Colors.white38,
                    letterSpacing: 1.5,
                  ),
                ),
                Text(
                  d['nome'] as String,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 19,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 24),
      PremiumCard(
        child: Stack(
          children: [
            const Positioned(
              right: -10,
              top: -5,
              child: Icon(
                Icons.directions_run_rounded,
                size: 160,
                color: Color(0x1119A94D),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'SUA SEMANA EM MOVIMENTO',
                  style: TextStyle(
                    fontSize: 10,
                    color: StriderUI.green,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                RichText(
                  text: TextSpan(
                    style: StriderUI.number.copyWith(
                      fontFamily: 'Montserrat',
                      fontSize: 68,
                    ),
                    children: [
                      TextSpan(text: km.toStringAsFixed(1)),
                      const TextSpan(
                        text: ' km',
                        style: TextStyle(
                          fontSize: 20,
                          color: Colors.white38,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Metrica('${semana.length}', 'corridas'),
                    Metrica(
                      paceTexto(km > 0 ? seconds / km : null),
                      'pace médio',
                      color: StriderUI.cyan,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  tempoAtivo(seconds),
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ).animate().fadeIn(duration: 350.ms).slideY(begin: .04),
      const SizedBox(height: 24),
      BannerLojaStrider(onPressed: _abrirStore),
      const SizedBox(height: 24),
      if (_plano != null) ...[
        BannerPro(plan: _plano!, onPressed: _abrirPlanos),
        const SizedBox(height: 24),
      ],
      const SizedBox(height: 12),
      PremiumCard(
        accent: StriderUI.cyan,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'VOCÊ NÃO CORRE SOZINHO.',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 23,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Encontre sua equipe. Transforme quilômetros em conquista coletiva.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => setState(() => _aba = 4),
              child: const Text('EXPLORAR CLÃS →'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      Row(
        children: [
          Expanded(
            child: PremiumCard(
              padding: const EdgeInsets.all(16),
              child: Metrica(
                ProgressaoCorrida.fromMap(d).kmJornada.toStringAsFixed(1),
                'km da jornada',
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PremiumCard(
              padding: const EdgeInsets.all(16),
              accent: StriderUI.amber,
              child: Metrica(
                ProgressaoCorrida.fromMap(d).patente,
                'patente',
                color: StriderUI.amber,
              ),
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _grupos() => [
    const Text(
      'ENCONTRE\nSEU CLÃ.',
      style: TextStyle(
        fontSize: 38,
        height: 1.05,
        fontWeight: FontWeight.w900,
        letterSpacing: -1.5,
      ),
    ),
    const SizedBox(height: 12),
    const Text(
      'Uma equipe faz cada quilômetro valer mais.',
      style: TextStyle(color: Colors.white54),
    ),
    const SizedBox(height: 24),
    FilledButton.icon(
      onPressed: _novaEquipe,
      icon: const Icon(Icons.add),
      label: const Text('CRIAR CLÃ'),
    ),
    const SizedBox(height: 24),
    if (_clans.isEmpty)
      const PremiumCard(
        child: Text(
          'Os clãs aparecem aqui. Crie o primeiro ou entre na sua conta para participar.',
        ),
      ),
    ..._clans.map(
      (c) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: PremiumCard(
          accent: c['frame'] == 'Cyber' ? StriderUI.cyan : StriderUI.green,
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: StriderAvatar(
                  avatar: c['photo_path'] == null
                      ? '⚡'
                      : 'photo:${c['photo_path']}',
                  frame: StriderUI.corMoldura(c['frame'] as String?),
                ),
                title: Text(
                  c['name'] as String,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                subtitle: Text(
                  '${c['members']} atletas · ${c['owner_name']}',
                  style: const TextStyle(color: Colors.white38, fontSize: 10),
                ),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => TelaClan(clan: c)),
                  );
                  _refresh();
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        if (!_contaObrigatoria()) return;
                        if (c['joined'] != true) {
                          try {
                            await _social.comando('strider_join_clan', {
                              'p_clan': c['id'],
                            });
                            await _refresh();
                          } catch (e) {
                            _toast(ServicoSocial.erro(e));
                          }
                        } else {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TelaClan(clan: c),
                            ),
                          );
                          _refresh();
                        }
                      },
                      child: Text(
                        c['joined'] == true ? 'VER PLACAR' : 'ENTRAR NO CLÃ',
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        compartilharConvite(context, clan: c['id'] as String),
                    icon: const Icon(Icons.ios_share, size: 20),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  ];
  List<Map<String, dynamic>> get _duelosExibidos {
    final meusClans = _clans
        .where((c) => c['joined'] == true)
        .map((c) => c['id'])
        .toSet();
    return _duels.where((d) {
      if (_arenaFiltro == 'open') {
        return d['status'] == 'open' &&
            DateTime.parse(d['ends_at'] as String).isAfter(DateTime.now());
      }
      if (_arenaFiltro == 'mine') {
        return d['creator_id'] == _social.uid ||
            d['opponent_id'] == _social.uid ||
            meusClans.contains(d['creator_clan']) ||
            meusClans.contains(d['opponent_clan']);
      }
      return true;
    }).toList();
  }

  List<Widget> _arena() => [
    const Text(
      'A RUA É\nSUA ARENA.',
      style: TextStyle(
        fontSize: 38,
        height: 1.05,
        fontWeight: FontWeight.w900,
        letterSpacing: -1.5,
      ),
    ),
    const SizedBox(height: 12),
    const Text(
      'Quem aceita primeiro garante o confronto.',
      style: TextStyle(color: Colors.white54),
    ),
    const SizedBox(height: 24),
    FilledButton.icon(
      onPressed: _novoDuelo,
      icon: const Icon(Icons.bolt),
      label: const Text('LANÇAR DESAFIO'),
    ),
    const SizedBox(height: 20),
    ArenaConvitesCard(
      onEntrar: (uri) => ConvitesStrider.pendente.value = uri,
      onCompartilhar: _convidarAmigo,
    ),
    const SizedBox(height: 24),
    Wrap(
      spacing: 8,
      children: {'open': 'Vagas abertas', 'mine': 'Meus duelos', 'all': 'Todos'}
          .entries
          .map(
            (e) => ChoiceChip(
              label: Text(e.value),
              selected: _arenaFiltro == e.key,
              onSelected: (_) => setState(() => _arenaFiltro = e.key),
            ),
          )
          .toList(),
    ),
    const SizedBox(height: 16),
    if (_duelosExibidos.isEmpty)
      const PremiumCard(
        accent: StriderUI.cyan,
        child: Text(
          'Sua próxima disputa começa aqui. Publique um desafio aberto.',
        ),
      ),
    ..._duelosExibidos.map(
      (d) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () async {
            if (!_contaObrigatoria()) return;
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TelaDuelo(id: d['id'] as String),
              ),
            );
            _refresh();
          },
          child: PremiumCard(
            accent: StriderUI.cyan,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      d['creator_clan'] == null ? '1 × 1' : 'CLÃ × CLÃ',
                      style: const TextStyle(
                        color: StriderUI.cyan,
                        fontWeight: FontWeight.w900,
                        fontSize: 10,
                        letterSpacing: 2,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      d['status'] == 'open'
                          ? 'VAGA ABERTA'
                          : d['status'] == 'active'
                          ? 'EM DISPUTA'
                          : d['status'] == 'draw'
                          ? 'EMPATE'
                          : d['status'] == 'finished'
                          ? 'ENCERRADO'
                          : 'CANCELADO',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  d['creator_name'] as String,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 21,
                  ),
                ),
                Text(
                  'vs ${d['opponent_name']}',
                  style: const TextStyle(color: Colors.white38, fontSize: 13),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text(
                      '${(d['score_a'] as num).toStringAsFixed(1)} — ${(d['score_b'] as num).toStringAsFixed(1)} km',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    const Spacer(),
                    Text(
                      d['stake'] == 0 ? 'AMISTOSO' : '🪙 ${d['stake']}',
                      style: const TextStyle(
                        color: StriderUI.amber,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  ];
  List<Widget> _perfil(Map<String, dynamic> d) => [
    Center(
      child: StriderAvatar(
        avatar: d['avatar'] as String,
        prestigio: (d['prestigio'] as num?)?.toInt() ?? 0,
        frameId: d['molduraEquipada'] as String?,
        radius: 50,
        frame: StriderUI.corMoldura(d['molduraEquipada'] as String?),
        story: _temStory(_social.uid),
      ),
    ),
    const SizedBox(height: 16),
    Text(
      d['nome'] as String,
      textAlign: TextAlign.center,
      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 25),
    ),
    Center(
      child: TextButton.icon(
        onPressed: _editar,
        icon: const Icon(Icons.edit_outlined, size: 16),
        label: const Text('Editar perfil e foto'),
      ),
    ),
    const SizedBox(height: 18),
    PainelPatente(
      progressao: ProgressaoCorrida.fromMap(d),
      corridas: (d['corridas'] as num).toInt(),
      ocupado: _prestigiando,
      onPrestigio: _ativarPrestigio,
    ),
    const SizedBox(height: 20),
    if (!_guest)
      ListTile(
        leading: const Icon(
          Icons.monitor_weight_outlined,
          color: StriderUI.green,
        ),
        title: const Text('Meus dados físicos'),
        subtitle: const Text('Peso, altura, idade e gênero · privado'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute<bool>(
              builder: (_) =>
                  TelaDadosFisicos(inicial: DadosFisicos.fromMap(d['fisico'])),
            ),
          );
          if (mounted) await _refresh();
        },
      ),
    ListTile(
      leading: const Icon(Icons.toll, color: StriderUI.amber),
      title: const Text('Molduras e inventário'),
      trailing: const Icon(Icons.chevron_right),
      onTap: _loja,
    ),
    ListTile(
      leading: const Icon(Icons.emoji_events_outlined, color: StriderUI.amber),
      title: const Text('Suas conquistas'),
      trailing: const Icon(Icons.chevron_right),
      onTap: _trofeus,
    ),
    const SizedBox(height: 24),
    PrateleiraApostador(
      visitante: Supabase.instance.client.auth.currentUser == null,
    ),
    PrateleiraTrofeus(
      key: ValueKey('rpg-$_conta'),
      visitante: _guest,
      revisao: (d['corridas'] as num).toInt(),
    ),
    ListTile(
      leading: const Icon(Icons.people_outline, color: StriderUI.green),
      title: const Text('Meus Amigos'),
      trailing: const Icon(Icons.chevron_right),
      onTap: _abrirAmigos,
    ),
    const SizedBox(height: 36),
    const Text(
      'HISTÓRICO DE CORRIDAS',
      style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.4),
    ),
    const SizedBox(height: 14),
    if (_corridas.isEmpty)
      const Text(
        'Seu primeiro treino aparece aqui.',
        style: TextStyle(color: Colors.white38),
      ),
    ..._corridas.map(
      (r) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: PremiumCard(
          padding: const EdgeInsets.all(16),
          child: InkWell(
            onTap: () => _detalhesAtividade(r),
            child: Row(
              children: [
                const Icon(Icons.route, color: StriderUI.green),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (r['atividade'] is Map)
                        Text(
                          (r['atividade'] as Map)['title'] as String? ??
                              'Atividade',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      Text(
                        '${(r['distanciaKm'] as num).toStringAsFixed(2)} km',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 22,
                        ),
                      ),
                      Text(
                        '${dataCurta(r['data'] as String)} · ${r['paceMedio']}',
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  tempoAtivo(r['segundosTotais'] as num),
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    const SizedBox(height: 24),
    ConfiguracoesConta(
      conectado: !_guest,
      onExcluir: _excluirConta,
      onSair: _sairConta,
    ),
  ];
  void _detalhesAtividade(Map<String, dynamic> r) {
    final a = Map<String, dynamic>.from(r['atividade'] as Map? ?? {});
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                a['title'] as String? ?? 'Sua atividade',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${(r['distanciaKm'] as num).toStringAsFixed(2)} km • ${tempoAtivo(r['segundosTotais'] as num)}',
              ),
              Text(
                {
                      'run': 'Corrida',
                      'walk': 'Caminhada',
                      'cycle': 'Ciclismo',
                    }[a['activity_type']] ??
                    'Corrida',
              ),
              if (a['tag'] != null) Text('${a['tag']} • ${a['effort']}'),
              const SizedBox(height: 16),
              Text(a['description'] as String? ?? ''),
              if ((a['private_notes'] as String? ?? '').isNotEmpty) ...[
                const Divider(height: 32),
                const Text(
                  'NOTAS PRIVADAS',
                  style: TextStyle(color: Colors.grey),
                ),
                Text(a['private_notes'] as String),
              ],
              if (a['media'] is List)
                MidiasAtividade(media: a['media'] as List),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _sairConta() async {
    if (_guest) {
      _contaObrigatoria();
      return;
    }
    try {
      await _social.client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      _toast('Não foi possível sair da conta.');
    }
  }

  Future<void> _abrirStore() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) =>
          const FractionallySizedBox(heightFactor: .92, child: TelaStore()),
    );
    if (mounted) _refresh();
  }

  Future<void> _loja() async {
    if (_dados == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TelaMolduras()),
    );
    _refresh();
  }

  void _trofeus() {
    double maior = 0, melhor = 0;
    for (final r in _corridas) {
      final km = (r['distanciaKm'] as num).toDouble();
      if (km > maior) maior = km;
      if (km > 0) {
        final p = (r['segundosTotais'] as num) / 60 / km;
        if (melhor == 0 || p < melhor) melhor = p;
      }
    }
    final meus = _duels
        .where(
          (d) =>
              d['creator_id'] == _social.uid || d['opponent_id'] == _social.uid,
        )
        .toList();
    final wins = meus
        .where(
          (d) =>
              d['status'] == 'finished' &&
              (d['winner_side'] == 0 ? d['creator_id'] : d['opponent_id']) ==
                  _social.uid,
        )
        .length;
    final ts = BancoDeTrofeus.obterTodos(
      maiorCorridaKm: maior,
      kmTotal: (_dados!['kmTotal'] as num).toDouble(),
      totalCorridas: _dados!['corridas'] as int,
      melhorPaceMinKm: melhor == 0 ? 999 : melhor,
      duelosParticipados: meus.where((d) => d['accepted_at'] != null).length,
      duelosVencidos: wins,
      moedasAcumuladas: _dados!['moedas'] as int,
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TelaConquistas(
          localItems: _guest
              ? ts
                    .map(
                      (t) => <String, dynamic>{
                        'id': t.id,
                        'title': t.titulo,
                        'description': t.descricao,
                        'category': t.categoria,
                        'rarity': t.raridade.name,
                        'unlocked': t.desbloqueado,
                      },
                    )
                    .toList()
              : null,
        ),
      ),
    );
  }
}

class TelaEditarPerfil extends StatefulWidget {
  final Map<String, dynamic> dados;
  const TelaEditarPerfil({super.key, required this.dados});
  @override
  State<TelaEditarPerfil> createState() => _TelaEditarPerfilState();
}

class _TelaEditarPerfilState extends State<TelaEditarPerfil> {
  late final TextEditingController _nome;
  late String _avatar;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _nome = TextEditingController(text: widget.dados['nome'] as String);
    _avatar = widget.dados['avatar'] as String;
  }

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _photo() async {
    setState(() => _busy = true);
    try {
      final path = await ServicoSocial.instance.escolherFoto('avatar');
      if (mounted && path != null) setState(() => _avatar = 'photo:$path');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final d = await ServicoArmazenamento.carregarDados();
      await ServicoArmazenamento.salvarDados(
        moedas: d['moedas'],
        nivel: d['nivel'],
        xp: d['xp'],
        kmTotal: d['kmTotal'],
        corridas: d['corridas'],
        nome: _nome.text,
        avatar: _avatar,
        molduraEquipada: d['molduraEquipada'],
        moldurasCompradas: List<String>.from(d['moldurasCompradas'] as List),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sua identidade')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: StriderAvatar(
            avatar: _avatar,
            prestigio: (widget.dados['prestigio'] as num?)?.toInt() ?? 0,
            frameId: widget.dados['molduraEquipada'] as String?,
            radius: 56,
            frame: StriderUI.corMoldura(
              widget.dados['molduraEquipada'] as String?,
            ),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _busy ? null : _photo,
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('ALTERAR PARA FOTO REAL'),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _nome,
          maxLength: 80,
          decoration: const InputDecoration(labelText: 'Seu nome'),
        ),
        const SizedBox(height: 20),
        const Text(
          'OU ESCOLHA UM AVATAR',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 14,
          runSpacing: 14,
          children: ['🏃', '🏃‍♀️', '⚡', '🔥', '🦁', '🦅', '👑', '🚀']
              .map(
                (emo) => GestureDetector(
                  onTap: _busy ? null : () => setState(() => _avatar = emo),
                  child: StriderAvatar(
                    avatar: emo,
                    frame: _avatar == emo ? StriderUI.green : Colors.white12,
                    radius: 25,
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 30),
        const Text(
          'A foto é recortada em círculo automaticamente. Sua moldura continua equipada.',
          style: TextStyle(color: Colors.white38, fontSize: 12),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'SALVANDO…' : 'SALVAR PERFIL'),
        ),
      ],
    ),
  );
}
