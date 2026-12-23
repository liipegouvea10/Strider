import '../modelos/modalidade_atividade.dart';
import '../social/desafiar_corredor.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import '../ui/cores_strider.dart';
import '../ui/card_corrida.dart' show tempoFeed;
import 'package:strider/l10n/texto_strider.dart';
import '../ui/celebracao_progressao.dart';
import '../stri/guia_strider.dart';
import '../stri/respostas_stri.dart';
import '../stri/tela_stri.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'hierarquia_patentes.dart';
import 'tela_conquistas.dart';
import 'tela_recordes_pessoais.dart';
import '../modelos/recordes_pessoais.dart';
import 'tela_estante_trofeus.dart';
import 'tela_planos.dart';
import 'tela_privacidade.dart';
import '../ui/emblema_progressao.dart';
import '../ui/atalho_estante_trofeus.dart';
import '../watch/receptor_strider_watch.dart';
import '../ui/emblema_boas_vindas.dart';
import '../ui/lotacao_clan.dart';
import '../ui/molduras_clan.dart';
import '../ui/avatar_ampliado.dart';
import 'historico_duelos.dart';
import '../social/tela_notificacoes.dart';
import '../social/duelo_deslizavel.dart';
import '../social/servico_push.dart';
import '../planilhas/modelo_planilha.dart';
import '../planilhas/servico_planilhas.dart';
import '../planilhas/tela_planilhas.dart';
import '../compartilhamento/tela_compartilhar_atividade.dart';
import 'historico_estatisticas.dart';
import 'detalhes_semana.dart';
import 'detalhes_corrida.dart';
import '../ui/feedback_strider.dart';
import '../ui/motivacao_corrida.dart';
import '../ui/celebracao_trofeus.dart';
import '../conquistas_recentes.dart';
import '../ui/convite_amigos_sheet.dart';
import 'tela_recortar_avatar.dart';
import 'dart:convert';
import '../ui/moldura_premium.dart';

import '../ui/duelos_controles.dart';
import '../ui/botao_seguir.dart';
import '../servico_feed.dart';
import 'dart:async';
import 'package:uuid/uuid.dart';
import '../modelos/progressao_corrida.dart';
import '../ui/painel_patente.dart';
import '../ui/grafico_evolucao_corridas.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../servico_armazenamento.dart';
import '../servico_social.dart';
import '../social/termos_strider.dart';
import '../convites_strider.dart';
import '../modelos/modelo_trofeu.dart';
import '../ui/strider_ui.dart';
import '../ui/seletor_idioma.dart';
import '../ui/icones_perfil.dart';
import '../ui/strider_bottom_bar.dart';
import '../ui/barra_abas_com_contadores.dart';
import '../social/servico_contadores_abas.dart';
import '../ui/arena_convites_card.dart';
import '../ui/configuracoes_conta.dart';
import '../servico_conta.dart';
import 'tela_molduras.dart';
import 'tela_dados_fisicos.dart';
import '../modelos/dados_fisicos.dart';
import 'tela_store.dart';
import 'tela_feed.dart';
import 'tela_desafios.dart';
import 'tela_amigos.dart';
import 'tela_publicar_corrida.dart';
import 'tela_explorar_clas.dart';
import 'tela_ranking.dart';
import '../servico_competicao.dart';
import '../ui/minha_conta.dart';
import '../servico_assinatura.dart';
import '../ui/loja_destaque.dart';
import 'telas_social.dart';
import 'tela_gps.dart';
import 'tela_login.dart';
import 'tela_boas_vindas.dart';

class TelaDashboard extends StatefulWidget {
  const TelaDashboard({super.key});
  @override
  State<TelaDashboard> createState() => _TelaDashboardState();
}

enum _AbaPerfil {
  progresso('Progresso', Icons.insights_outlined),
  atividades('Atividades', Icons.directions_run_outlined),
  trofeus('Troféus', Icons.emoji_events_outlined),
  mais('Mais', Icons.menu_rounded);

  const _AbaPerfil(this.titulo, this.icone);
  final String titulo;
  final IconData icone;
}

class _TelaDashboardState extends State<TelaDashboard>
    with WidgetsBindingObserver {
  final _social = ServicoSocial.instance;
  Map<String, dynamic>? _dados;
  List<Map<String, dynamic>> _corridas = [], _stories = [], _duels = [];
  final _listaClas = ValueNotifier<List<Map<String, dynamic>>>(const []);
  List<Map<String, dynamic>> get _clans => _listaClas.value;
  final _clasAbertos = ValueNotifier(false);
  int _aba = 0;
  _AbaPerfil _abaPerfil = _AbaPerfil.progresso;
  final _rolagemPerfil = ScrollController();
  final _inicioAbasPerfil = GlobalKey();
  final _painelPatentePerfil = GlobalKey();
  static const _dicaStriVista = 'stri_dica_vista';
  bool _mostrarDicaStri = false, _striAberto = false;
  bool _dicaStriPreparada = false;
  final _beneficiosPro =
      ValueNotifier<({PlanoStrider plano, bool temPlanilhas})?>(null);
  int _revisaoBeneficiosPro = 0;
  bool _planosProAbertos = false;
  late final _contadoresAbas = ServicoContadoresAbas(ServicoFeed());
  String _arenaFiltro = 'open';
  Map<String, dynamic> _perfilRede = {};
  final _amizades = <String, String>{};
  final _amigosOcupados = <String>{};
  bool _loading = true, _refreshing = false, _active = true;
  bool _excluindoConta = false;
  bool _prestigiando = false;
  String? _error;
  Timer? _clock;
  int _tick = 0;
  late String _conta;
  late ConquistasRecentes _conquistas;
  bool _fluxoTreino = false,
      _celebrando = false,
      _consultandoConquistas = false;
  StreamSubscription<AuthState>? _auth;
  RealtimeChannel? _community;
  bool get _guest => _conta == 'visitante';
  bool _escolhendoTreino = false;
  TreinoPlanilha? _proximoTreino;
  bool _consultandoPlanilhas = false;
  @override
  void initState() {
    super.initState();
    _conta = ServicoArmazenamento.contaAtual;
    _conquistas = ConquistasRecentes.para(_conta);
    unawaited(_conquistas.carregar().catchError((_) {}));
    WidgetsBinding.instance.addObserver(this);
    ServicoArmazenamento.estadoSync.addListener(_sync);
    ServicoArmazenamento.dadosLocais.addListener(_local);
    ReceptorStriderWatch.sincronizada.addListener(_watchSincronizada);
    WidgetsBinding.instance.addPostFrameCallback((_) => _watchSincronizada());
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
    }, onError: (Object _) {});
    if (!_guest) {
      _community = _social.client.channel('strider-community-$_conta');
      for (final table in [
        'strider_duels',
        'strider_follows',
        'strider_clans',
        'strider_clan_members',
        'strider_media',
      ]) {
        _community!.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: table,
          callback: (_) {
            if (!mounted || !_active) return;
            if (table == 'strider_follows') {
              _carregarAmizades();
            } else {
              _refresh();
            }
          },
        );
      }
      _community!.subscribe();
    }
    _refresh();
    unawaited(_atualizarPlanilhas());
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
    if (_active) {
      _refresh();
      unawaited(_atualizarPlanilhas());
      if (_beneficiosPro.value != null) unawaited(_atualizarBeneficiosPro());
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _beneficiosPro.dispose();
    _rolagemPerfil.dispose();
    _listaClas.dispose();
    _clasAbertos.dispose();
    _auth?.cancel();
    _community?.unsubscribe();
    ServicoArmazenamento.estadoSync.removeListener(_sync);
    ServicoArmazenamento.dadosLocais.removeListener(_local);
    ReceptorStriderWatch.sincronizada.removeListener(_watchSincronizada);
    ConvitesStrider.pendente.removeListener(_convite);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _sync() {
    if (mounted && !ServicoArmazenamento.estadoSync.value.sincronizando) {
      _local();
      if (ServicoArmazenamento.estadoSync.value.pendentes == 0) {
        unawaited(_atualizarConquistas());
      }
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
        if (_aba == 0) unawaited(_prepararDicaStri());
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

  void _watchSincronizada() {
    final notice = ReceptorStriderWatch.sincronizada.value;
    if (!mounted || notice == null || notice['owner'] != _conta || _guest) {
      return;
    }
    ReceptorStriderWatch.sincronizada.value = null;
    _refresh();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: TextoStrider('Corrida sincronizada do seu relógio!'),
      ),
    );
  }

  Future<void> _refresh() async {
    if (_refreshing || _excluindoConta) return;
    _refreshing = true;
    await _local();
    try {
      if (!_guest) {
        if (_beneficiosPro.value == null) unawaited(_atualizarBeneficiosPro());
        unawaited(
          ServicoPlanilhas(_conta).retomarPendencias().catchError((_) {}),
        );
        await ServicoArmazenamento.sincronizar();
        final hub = await _social.hub();
        final duels = await _social.lista('strider_duel_list');
        final ocultos = await duelosOcultosNesteAparelho(_conta);

        unawaited(_atualizarConquistas());
        if (mounted &&
            !_excluindoConta &&
            ServicoArmazenamento.contaAtual == _conta) {
          _listaClas.value = (hub['clans'] as List)
              .map((v) => Map<String, dynamic>.from(v as Map))
              .toList();
          setState(() {
            _stories = (hub['stories'] as List)
                .map((v) => Map<String, dynamic>.from(v as Map))
                .toList();
            _duels = duels.where((d) => !ocultos.contains(d['id'])).toList();
            _error = null;
          });
          unawaited(_carregarAmizades());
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

  int _revisaoRede = 0;
  Future<void> _carregarAmizades() async {
    final revisao = ++_revisaoRede;
    final owner = _social.uid;
    if (owner == null) return;
    try {
      final perfil = await ServicoFeed().pagina('strider_social_profile', {
        'p_id': owner,
      });
      final ids = _duels
          .map((d) => d['creator_id'])
          .whereType<String>()
          .toSet();
      final rows = ids.isEmpty
          ? []
          : await _social.client
                .from('strider_follows')
                .select('followed')
                .eq('follower', owner)
                .inFilter('followed', ids.toList());
      if (mounted && _social.uid == owner && revisao == _revisaoRede) {
        setState(() {
          _perfilRede = perfil;
          _amizades.clear();
          for (final row in rows) {
            _amizades[row['followed'] as String] = 'following';
          }
        });
      }
    } catch (_) {
      /* O mural continua disponível offline. */
    }
  }

  Future<void> _amizadeDuelo(Map<String, dynamic> duelo) async {
    final target = duelo['creator_id'] as String;
    if (!_contaObrigatoria() || _amigosOcupados.contains(target)) return;
    setState(() => _amigosOcupados.add(target));
    try {
      final ativo = _amizades[target] != 'following';
      final corredor = duelo['creator_card'] as Map? ?? {};
      if (!ativo &&
          !await confirmarDeixarDeSeguir(
            context,
            nome: duelo['creator_name'],
            avatar: corredor['avatar'],
            moldura: corredor['frame'],
          )) {
        return;
      }
      if (!mounted || ServicoArmazenamento.contaAtual != _conta) return;
      await ServicoFeed().seguir(target, ativo);
      if (mounted) {
        setState(() => _amizades[target] = ativo ? 'following' : 'none');
      }
      await _carregarAmizades();
    } catch (e) {
      if (mounted) _toast(ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => _amigosOcupados.remove(target));
    }
  }

  Future<void> _atualizarConquistas() async {
    if (_guest || _consultandoConquistas || _excluindoConta) return;
    _consultandoConquistas = true;
    try {
      final pages = await Future.wait([
        ServicoCompeticao().ler('strider_achievements'),
        ServicoCompeticao().ler('strider_rpg_trophies'),
      ]);
      if (!mounted || ServicoArmazenamento.contaAtual != _conta) return;
      await _conquistas.registrar([
        for (final page in pages)
          for (final item in (page['items'] as List? ?? []))
            Map<String, dynamic>.from(item as Map),
      ]);
      await _mostrarConquistas();
    } catch (_) {
      // Apresentação é opcional: nenhuma falha de rede bloqueia o salvamento local.
    } finally {
      _consultandoConquistas = false;
    }
  }

  Future<void> _mostrarConquistas() async {
    if (!mounted ||
        !_active ||
        _fluxoTreino ||
        _celebrando ||
        _prestigiando ||
        _excluindoConta ||
        ServicoArmazenamento.contaAtual != _conta ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final items = _conquistas.pendentes;
    if (items.isEmpty) return;
    _celebrando = true;
    try {
      await showDialog<void>(
        context: context,
        builder: (_) => CelebracaoTrofeus(trofeus: items),
      );
      await _conquistas.confirmar(items.map((e) => e['id'] as String).toSet());
    } finally {
      _celebrando = false;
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
          content: const TextoStrider(
            'A quilometragem da jornada e sua patente recomeçam do zero. Seus quilômetros de carreira, corridas, moedas, troféus e molduras serão preservados. Você receberá uma nova estrela no avatar.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const TextoStrider('CANCELAR'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const TextoStrider('ATIVAR'),
            ),
          ],
        ),
      );
      if (aceita != true ||
          !mounted ||
          ServicoArmazenamento.contaAtual != account) {
        return;
      }
      final progressoSalvo = await _social.client.rpc(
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
        final salvo = progressoSalvo as Map;
        await celebrarProgressao(
          context,
          progresso: ProgressaoCorrida(
            kmCarreira: (salvo['km_total'] as num).toDouble(),
            kmBase: (salvo['prestige_base_km'] as num).toDouble(),
            prestigio: (salvo['prestige'] as num).toInt(),
          ),
          novoPrestigio: true,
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

  bool _loginConviteAberto = false;
  bool _mostraDesafios = false;

  Future<void> _convite() async {
    final uri = ConvitesStrider.pendente.value;
    if (uri == null || !mounted) return;
    if (_guest) {
      if (_loginConviteAberto) return;
      _loginConviteAberto = true;
      try {
        await Navigator.of(
          context,
        ).push<void>(MaterialPageRoute(builder: (_) => const TelaLogin()));
      } finally {
        _loginConviteAberto = false;
      }
      return;
    }
    ConvitesStrider.consumir();
    final id = uri.pathSegments.isEmpty ? '' : uri.pathSegments.first;
    if (!RegExp(r'^[a-fA-F0-9-]{36}$').hasMatch(id)) {
      _toast('Convite inválido.');
      return;
    }
    if (uri.host == 'training') {
      await _abrirPlanilhas(sessao: id);
      return;
    }
    if (uri.host == 'challenge') {
      await abrirDesafio(context, id);
      return;
    }
    if (uri.host == 'post') {
      await abrirPublicacao(context, ServicoFeed(), {'id': id});
      return;
    }
    if (uri.host == 'profile') {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => PerfilCorredor(id: id, service: ServicoFeed()),
        ),
      );
      return;
    }
    if (uri.host == 'duel') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => TelaDuelo(id: id, porLink: true)),
      );
    } else {
      try {
        final clan = await ServicoFeed().pagina('strider_public_clan', {
          'p_clan': id,
        });
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => TelaClan(clan: clan)),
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
  Future<void> _atualizarPlanilhas() async {
    if (_guest || _consultandoPlanilhas) return;
    _consultandoPlanilhas = true;
    try {
      final servico = ServicoPlanilhas(_conta);
      final locais = await servico.listar(apenasLocal: true);
      if (!mounted || ServicoArmazenamento.contaAtual != _conta) return;
      if (locais.isNotEmpty) {
        final local = locais.where((p) => !p.encerrado).firstOrNull;
        setState(() => _proximoTreino = local?.proximo(DateTime.now()));
      }
      if (await servico.verificarAcesso() != true) {
        if (mounted) setState(() => _proximoTreino = null);
        return;
      }
      final planos = await servico.listar();
      if (!mounted || ServicoArmazenamento.contaAtual != _conta) return;
      final plano = planos.where((p) => !p.encerrado).firstOrNull;
      setState(() => _proximoTreino = plano?.proximo(DateTime.now()));
    } catch (_) {
      // Um problema de sincronização da planilha não bloqueia o painel.
    } finally {
      _consultandoPlanilhas = false;
    }
  }

  Future<({bool? acesso, PlanoTreino? plano})> _opcoesPlanilha() async {
    if (_guest) return (acesso: false, plano: null);
    final servico = ServicoPlanilhas(_conta);
    final acesso = await servico.verificarAcesso();
    final planos = acesso == true ? await servico.listar() : <PlanoTreino>[];
    return (
      acesso: acesso,
      plano: planos.where((p) => !p.encerrado).firstOrNull,
    );
  }

  Future<void> _escolherTreino() async {
    if (_escolhendoTreino || _fluxoTreino) return;
    _escolhendoTreino = true;
    try {
      Map<String, dynamic>? emAndamento;
      try {
        emAndamento = await ServicoArmazenamento.carregarTreinoEmAndamento(
          _conta,
        );
      } catch (_) {
        // O GPS trata falhas de leitura da atividade ao abrir.
      }
      if (!mounted || ServicoArmazenamento.contaAtual != _conta) return;
      if (emAndamento != null) {
        await _gps();
        return;
      }
      var opcoes = _opcoesPlanilha();
      var selecionada = ModalidadeAtividade.corrida;
      final escolha =
          await showModalBottomSheet<
            ({
              ModalidadeAtividade? modalidade,
              TreinoPlanilha? treino,
              bool agenda,
            })
          >(
            context: context,
            showDragHandle: true,
            isScrollControlled: true,
            builder: (sheet) => StatefulBuilder(
              builder: (context, atualizarSheet) => SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
                  child: FutureBuilder(
                    future: opcoes,
                    builder: (context, snapshot) {
                      final agora = DateTime.now();
                      final plano = snapshot.data?.plano;
                      final proximo = plano?.proximo(agora);
                      final hoje =
                          proximo != null &&
                          diaPlanilha(proximo.data) == diaPlanilha(agora);
                      final carregando =
                          snapshot.connectionState != ConnectionState.done;
                      final indisponivel =
                          !carregando &&
                          (snapshot.hasError || snapshot.data?.acesso == null);
                      final titulo = indisponivel
                          ? 'Acesso à planilha indisponível'
                          : hoje
                          ? 'Próximo treino'
                          : snapshot.data?.acesso == true
                          ? (plano == null
                                ? 'Escolher planilha'
                                : 'Ver planilha')
                          : 'Conhecer a Planilha Strider';
                      final detalhe = proximo == null
                          ? snapshot.data?.acesso == true
                                ? (plano == null
                                      ? 'Escolher planilha'
                                      : 'Ver agenda')
                                : 'Ver opções de acesso'
                          : mensagemStrider(context, proximo.tipo) +
                                (proximo.segundosPrevistos == 0
                                    ? ''
                                    : ' · ${tempoFeed(proximo.segundosPrevistos)}');
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextoStrider(
                            'Escolha seu treino',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 16),
                          const TextoStrider('Atividade livre'),
                          const SizedBox(height: 8),
                          PremiumCard(
                            padding: EdgeInsets.zero,
                            borderColor: Colors.transparent,
                            child: Column(
                              children: [
                                for (final m in const [
                                  ModalidadeAtividade.corrida,
                                  ModalidadeAtividade.ciclismo,
                                ]) ...[
                                  if (m != ModalidadeAtividade.corrida)
                                    const Divider(
                                      height: 1,
                                      indent: 16,
                                      endIndent: 16,
                                    ),
                                  ListTile(
                                    selected: m == selecionada,
                                    selectedColor: verdeStrider,
                                    selectedTileColor:
                                        StriderUI.selectedSurface,
                                    leading: Icon(m.icone, color: verdeStrider),
                                    title: TextoStrider(
                                      m == ModalidadeAtividade.corrida
                                          ? 'Corrida livre'
                                          : m.nome,
                                    ),
                                    subtitle: m == ModalidadeAtividade.corrida
                                        ? const TextoStrider(
                                            'Corra, caminhe ou alterne os dois.',
                                          )
                                        : null,
                                    trailing: m == selecionada
                                        ? const Icon(Icons.check_rounded)
                                        : null,
                                    onTap: () =>
                                        atualizarSheet(() => selecionada = m),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () => Navigator.pop(sheet, (
                              modalidade: selecionada,
                              treino: null,
                              agenda: false,
                            )),
                            child: const TextoStrider('Continuar'),
                          ),
                          const SizedBox(height: 22),
                          const TextoStrider('Planilha Strider'),
                          const SizedBox(height: 8),
                          PremiumCard(
                            padding: EdgeInsets.zero,
                            borderColor: Colors.transparent,
                            child: ListTile(
                              leading: const Icon(
                                Icons.calendar_month_outlined,
                                color: verdeStrider,
                              ),
                              title: TextoStrider(titulo),
                              subtitle: carregando
                                  ? const TextoStrider(
                                      'Verificando sua planilha…',
                                    )
                                  : indisponivel
                                  ? const TextoStrider('Tentar novamente')
                                  : proximo == null
                                  ? TextoStrider(detalhe)
                                  : Text(
                                      hoje
                                          ? detalhe
                                          : '$detalhe · ${mensagemStrider(context, 'Ver agenda')}',
                                    ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: carregando
                                  ? null
                                  : indisponivel
                                  ? () => atualizarSheet(
                                      () => opcoes = _opcoesPlanilha(),
                                    )
                                  : () => Navigator.pop(sheet, (
                                      modalidade: null,
                                      treino: hoje ? proximo : null,
                                      agenda: plano != null && !hoje,
                                    )),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          );
      if (escolha == null ||
          !mounted ||
          ServicoArmazenamento.contaAtual != _conta) {
        return;
      }
      if (escolha.treino case final treino?) {
        await _gps(treino: treino, iniciarGuiado: true);
      } else if (escolha.modalidade case final modalidade?) {
        await _gps(modalidade: modalidade);
      } else {
        await _abrirPlanilhas(agenda: escolha.agenda);
      }
    } finally {
      _escolhendoTreino = false;
    }
  }

  Future<void> _abrirPlanilhas({String? sessao, bool agenda = false}) async {
    if (!_contaObrigatoria()) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TelaPlanilhas(
          conta: _conta,
          sessao: sessao,
          abrirAgendaAoEntrar: agenda,
          iniciar: (treino, salvar) =>
              _gps(treino: treino, salvarTreino: salvar),
        ),
      ),
    );
    if (mounted) unawaited(_atualizarPlanilhas());
  }

  Future<void> _gps({
    ModalidadeAtividade modalidade = ModalidadeAtividade.corrida,
    TreinoPlanilha? treino,
    bool iniciarGuiado = false,
    Future<void> Function(Map<String, dynamic>)? salvarTreino,
  }) async {
    if (_fluxoTreino) return;
    _fluxoTreino = true;
    final locaisAntes = _guest
        ? _trofeusLocais()
              .where((t) => t['unlocked'] == true)
              .map((t) => t['id'])
              .toSet()
        : <dynamic>{};
    final progressoAntes = _dados == null
        ? null
        : ProgressaoCorrida.fromMap(_dados!);
    final kmAntes = (_dados?['kmTotal'] as num? ?? 0).toDouble();
    unawaited(_atualizarConquistas());
    try {
      await _conquistas.registrar([
        for (final f in EstiloMoldura.catalogo.where(
          (f) => f.km != null && kmAntes >= f.km!,
        ))
          {
            'id': 'frame-${f.id}',
            'frame': f.id,
            'title': 'Moldura ${f.nome}',
            'unlocked': true,
          },
      ], silencioso: true);
    } catch (_) {
      /* Feedback não bloqueia o treino. */
    }
    final pendentesAntes = _conquistas.pendentes.map((t) => t['id']).toSet();
    try {
      if (!mounted) return;
      final result = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (_) => TelaGps(
            treino: treino,
            iniciarGuiado: iniciarGuiado,
            modalidade: modalidade,
          ),
        ),
      );
      if (!mounted) return;
      if (result?['idCorrida'] != null) {
        if (result?['training_id'] is String) {
          try {
            if (salvarTreino != null && result!['training_id'] == treino?.id) {
              await salvarTreino(result);
            } else {
              await ServicoPlanilhas(_conta).registrarResultado(result!);
            }
          } catch (erro) {
            debugPrint(
              'Falha ao associar a corrida à planilha: ${erro.runtimeType}',
            );
          }
          if (!mounted) return;
        }
        String? motivacao;
        List<RecordeAtingido> recordes = [];
        final atividade = ModalidadeAtividade.doRegistro(
          result?['resumo'] as Map? ?? {},
        );
        if (atividade.pontuaCorrida) {
          var historico = <Map<String, dynamic>>[];
          if (ServicoArmazenamento.contaAtual == _conta) {
            try {
              historico = await ServicoArmazenamento.carregarCorridas(
                incluirOcultas: true,
              );
            } catch (_) {
              // O resumo ainda aparece com uma mensagem sem contagem.
            }
          }
          if (!mounted || ServicoArmazenamento.contaAtual != _conta) return;
          recordes = recordesDaAtividade(
            historico,
            result!['idCorrida'] as String,
          );
          motivacao = mensagemMotivacaoCorrida(
            context,
            historico,
            result['idCorrida'] as String,
            DateTime.now(),
          );
        }
        await showDialog<void>(
          context: context,
          barrierColor: const Color(0xCC0A0A0A),
          builder: (_) => TreinoConcluido(
            km: result?['km'] as num? ?? 0,
            tempo: result?['duracao'] as String? ?? '',
            pace: result?['pace'] as String? ?? '',
            kcal: result?['kcal'] as String? ?? '—',
            motivacao: motivacao,
            recordes: recordes,
            onAbrirRecordes: recordes.isEmpty
                ? null
                : () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => DetalhesCorrida(
                        Map<String, dynamic>.from(result!['resumo'] as Map),
                        recordesLocais: recordes,
                      ),
                    ),
                  ),
            rotuloRitmo: atividade.pontuaCorrida
                ? 'Pace médio'
                : atividade.tituloFrequencia,
            onCompartilhar: result?['resumo'] is Map
                ? () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => TelaCompartilharAtividade(
                        atividade: Map<String, dynamic>.from(
                          result!['resumo'] as Map,
                        ),
                      ),
                    ),
                  )
                : null,
          ),
        );
        if (!mounted) return;
        if (progressoAntes != null &&
            ServicoArmazenamento.contaAtual == _conta &&
            atividade.pontuaCorrida) {
          await _local();
          if (!mounted || ServicoArmazenamento.contaAtual != _conta) return;
          final progressoDepois = ProgressaoCorrida.fromMap(_dados!);
          if (progressoAntes.prestigio == progressoDepois.prestigio &&
              progressoDepois.patenteAtual.index >
                  progressoAntes.patenteAtual.index) {
            await celebrarProgressao(context, progresso: progressoDepois);
            if (!mounted || ServicoArmazenamento.contaAtual != _conta) return;
          }
        }
        final contaResumo = ServicoArmazenamento.contaAtual;
        final futuras = !atividade.pontuaCorrida
            ? null
            : _conquistasAposCorrida(
                kmAntes,
                pendentesAntes,
                locaisAntes,
                contaResumo,
              );
        if (result?['resumo'] is Map) {
          await Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => DetalhesCorrida(
                Map<String, dynamic>.from(result!['resumo'] as Map),
                onPublicar: _guest
                    ? null
                    : () => _publicarCorrida(result['idCorrida'] as String),
                conquistasFuturas: futuras,
                onConquistasExibidas: (novas) {
                  if (ServicoArmazenamento.contaAtual == contaResumo) {
                    unawaited(
                      _conquistas.confirmar(
                        novas.map((t) => t['id'] as String).toSet(),
                      ),
                    );
                  }
                },
              ),
            ),
          );
          if (!mounted) return;
        }
      }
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
    } finally {
      _fluxoTreino = false;
      if (mounted) unawaited(_mostrarConquistas());
      if (mounted) unawaited(_atualizarConquistas());
    }
  }

  Future<List<Map<String, dynamic>>> _conquistasAposCorrida(
    double kmAntes,
    Set<dynamic> pendentesAntes,
    Set<dynamic> locaisAntes,
    String conta,
  ) async {
    final novas = <Map<String, dynamic>>[];
    try {
      await ServicoArmazenamento.sincronizar().timeout(
        const Duration(seconds: 12),
      );
      if (!mounted || ServicoArmazenamento.contaAtual != conta) return novas;
      await _local();
      await _atualizarConquistas();
      if (!mounted || ServicoArmazenamento.contaAtual != conta) return novas;
      novas.addAll(
        _conquistas.pendentes.where((t) => !pendentesAntes.contains(t['id'])),
      );
      if (_guest) {
        novas.addAll(
          _trofeusLocais().where(
            (t) => t['unlocked'] == true && !locaisAntes.contains(t['id']),
          ),
        );
      }
      final kmDepois = _guest
          ? ((await ServicoArmazenamento.carregarDados())['kmTotal'] as num)
          : ((await _social.client
                    .from('strider_profiles')
                    .select('km_total')
                    .eq('user_id', _social.uid!)
                    .single()
                    .timeout(const Duration(seconds: 10)))['km_total']
                as num);
      for (final frame in EstiloMoldura.catalogo.where((f) => f.km != null)) {
        if (kmAntes < frame.km! && kmDepois >= frame.km!) {
          novas.add({
            'id': 'frame-${frame.id}',
            'frame': frame.id,
            'title': 'Moldura ${frame.nome}',
          });
        }
      }
    } catch (_) {
      /* A sincronização posterior apresenta conquistas confirmadas. */
    }

    if (ServicoArmazenamento.contaAtual != conta) return [];
    try {
      await _conquistas.registrar([
        for (final t in novas.where((t) => t['frame'] != null))
          {...t, 'unlocked': true},
      ]);
    } catch (_) {
      /* A tela ainda pode apresentar o resultado confirmado. */
    }
    if (mounted) unawaited(_mostrarConquistas());
    return novas;
  }

  Future<void> _excluirConta() async {
    if (_guest || _excluindoConta) return;
    setState(() => _excluindoConta = true);
    try {
      await ServicoConta(_social.client).excluirPermanentemente();
      ConvitesStrider.consumir();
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

  Future<void> _explorarClas() async {
    if (!_contaObrigatoria()) return;
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const TelaExplorarClas()));
    if (mounted) _refresh();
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

  Future<void> _convidarNoStrider(BuildContext origin) async {
    if (!_contaObrigatoria()) return;
    final pessoa = await Navigator.push<Map<String, dynamic>>(
      origin,
      MaterialPageRoute(
        builder: (_) =>
            const TelaAmigos(escopo: 'following', selecionarCorredor: true),
      ),
    );
    if (!origin.mounted || pessoa == null) return;
    await desafiarCorredor(
      origin,
      id: pessoa['id'],
      nome: pessoa['name'],
      service: ServicoFeed(),
    );
    if (mounted) unawaited(_refresh());
  }

  Future<void> _enviarLinkDuelo(BuildContext origin) async {
    if (!_contaObrigatoria()) return;
    final conta = _social.uid;
    if (conta == null) return;
    final agora = DateTime.now();
    final abertos = _duels.where((duelo) {
      final fim = DateTime.tryParse('${duelo['ends_at']}');
      return duelo['creator_id'] == conta &&
          duelo['status'] == 'open' &&
          duelo['invited_user'] == null &&
          fim != null &&
          fim.isAfter(agora);
    }).toList();
    final String? id;
    if (abertos.isEmpty) {
      id = await Navigator.push<String>(
        origin,
        MaterialPageRoute(
          builder: (_) => TelaCriarDuelo(clans: _clans, paraConvite: true),
        ),
      );
      if (id != null && mounted) unawaited(_refresh());
    } else if (abertos.length == 1) {
      id = abertos.single['id'] as String;
    } else {
      id = await showModalBottomSheet<String>(
        context: origin,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(
                title: TextoStrider('Qual duelo você quer compartilhar?'),
              ),
              for (final duelo in abertos)
                ListTile(
                  title: TextoStrider(modalidadeDuelo(duelo['period'])),
                  subtitle: Text(dataDuelo(duelo['ends_at'])),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(sheet, duelo['id'] as String),
                ),
            ],
          ),
        ),
      );
    }
    if (!origin.mounted || id == null || _social.uid != conta) return;
    final link = ConvitesStrider.linkDuelo(id).toString();
    final copiar = await showModalBottomSheet<bool>(
      context: origin,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextoStrider(
                'Link do duelo',
                style: Theme.of(sheet).textTheme.titleLarge,
              ),
              ListTile(
                leading: const Icon(Icons.copy_outlined, color: verdeStrider),
                title: const TextoStrider('Copiar link'),
                onTap: () => Navigator.pop(sheet, true),
              ),
              ListTile(
                leading: const Icon(Icons.ios_share, color: verdeStrider),
                title: const TextoStrider('Compartilhar'),
                onTap: () => Navigator.pop(sheet, false),
              ),
            ],
          ),
        ),
      ),
    );
    if (!origin.mounted || copiar == null || _social.uid != conta) return;
    if (copiar) {
      await Clipboard.setData(ClipboardData(text: link));
      if (mounted) _toast(mensagemStrider(context, 'Link copiado'));
    } else {
      await compartilharConvite(origin, duel: id);
    }
  }

  Future<void> _prepararDicaStri() async {
    if (_dicaStriPreparada || _dados == null) return;
    _dicaStriPreparada = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || _striAberto || prefs.getBool(_dicaStriVista) == true) {
        return;
      }
      if (_aba != 0) {
        _dicaStriPreparada = false;
        return;
      }
      setState(() => _mostrarDicaStri = true);
      await prefs.setBool(_dicaStriVista, true);
    } catch (_) {
      // O acesso ao chat continua disponível.
    }
  }

  Future<void> _dispensarDicaStri() async {
    if (_mostrarDicaStri) setState(() => _mostrarDicaStri = false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_dicaStriVista, true);
    } catch (_) {
      // O acesso ao chat continua disponível.
    }
  }

  Future<void> _atualizarBeneficiosPro() async {
    if (!mounted || _guest || _excluindoConta || _social.uid != _conta) return;
    final revisao = ++_revisaoBeneficiosPro;
    try {
      final plano = await ServicoCompeticao().plano();
      final temPlanilhas =
          !plano.pro &&
          await ServicoPlanilhas(_conta).verificarAcesso() == true;
      if (mounted &&
          !_excluindoConta &&
          revisao == _revisaoBeneficiosPro &&
          _social.uid == _conta) {
        _beneficiosPro.value = (plano: plano, temPlanilhas: temPlanilhas);
      }
    } catch (_) {
      // Mantém o último plano confirmado até a próxima consulta.
    }
  }

  Future<void> _abrirPlanosPro() async {
    if (_planosProAbertos || ServicoArmazenamento.contaAtual != _conta) return;
    _planosProAbertos = true;
    try {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => const TelaPlanos()),
      );
      if (mounted) await _atualizarBeneficiosPro();
    } finally {
      _planosProAbertos = false;
    }
  }

  Widget _convitePro(String nome, {required EdgeInsets padding}) {
    if (_guest) return const SizedBox.shrink();
    return ValueListenableBuilder(
      valueListenable: _beneficiosPro,
      builder: (context, beneficios, _) {
        if (beneficios == null || beneficios.plano.pro) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: padding,
          child: ConviteProStrider(
            nome: nome,
            temPlanilhas: beneficios.temPlanilhas,
            onAbrir: _abrirPlanosPro,
          ),
        );
      },
    );
  }

  Future<ContextoStri> _contextoStri(String texto) async {
    if (ServicoArmazenamento.contaAtual != _conta) return const ContextoStri();
    final pergunta = normalizarStri(texto);
    final d = _dados;
    final buscaTreino = RegExp(
      r'\b(?:treino de hoje|proximo treino|meu treino|qual treino)\b',
    ).hasMatch(pergunta);
    String? treino, sincronizacao;
    if (buscaTreino && !_guest) {
      final locais = await ServicoPlanilhas(
        _conta,
      ).listar(apenasLocal: true).timeout(const Duration(seconds: 3));
      if (!mounted || ServicoArmazenamento.contaAtual != _conta) {
        return const ContextoStri();
      }
      final ativo = locais.where((p) => !p.encerrado).firstOrNull;
      final agora = DateTime.now();
      final proximo = ativo?.proximo(agora);
      if (proximo != null) {
        final quando = diaPlanilha(proximo.data) == diaPlanilha(agora)
            ? 'hoje'
            : '${proximo.data.day.toString().padLeft(2, '0')}/${proximo.data.month.toString().padLeft(2, '0')}';
        final hora =
            '${proximo.data.hour.toString().padLeft(2, '0')}:${proximo.data.minute.toString().padLeft(2, '0')}';
        treino =
            'Seu próximo treino é ${proximo.tipo}, $quando às $hora. Abra a ficha para conferir as etapas.';
      }
    }
    final buscaSync = RegExp(
      r'\b(?:sincronizou|sincronizacao|sincronizar|salvou|sumiu|nao apareceu)\b',
    ).hasMatch(pergunta);
    if (buscaSync &&
        RegExp(r'\b(?:corrida|atividade|dados|gps)\b').hasMatch(pergunta)) {
      sincronizacao = await _situacaoCorridaStri();
    }
    if (ServicoArmazenamento.contaAtual != _conta) return const ContextoStri();
    return ContextoStri(
      progressao: d == null ? null : ProgressaoCorrida.fromMap(d),
      treino: treino,
      sincronizacao: sincronizacao,
    );
  }

  Future<String> _situacaoCorridaStri() async {
    final corridas = await ServicoArmazenamento.carregarCorridas().timeout(
      const Duration(seconds: 3),
    );
    if (corridas.isEmpty) {
      return 'Ainda não encontrei atividades salvas neste aparelho. Confira Minhas Atividades.';
    }
    if (_guest) {
      return 'Sua última atividade está salva no aparelho. Você está no modo visitante.';
    }
    final id = corridas.first['id'];
    if (id is! String) {
      return 'Sua última atividade aparece no aparelho. Confira os detalhes em Minhas Atividades.';
    }
    final fila = await ServicoArmazenamento.operacoesPendentes().timeout(
      const Duration(seconds: 3),
    );
    final envios = fila.where((op) {
      if (op['tipo'] == 'run') return op['chave'] == id;
      if (op['tipo'] != 'activity' || op['dados'] is! String) return false;
      final dados = jsonDecode(op['dados']! as String);
      return dados is Map && dados['id'] == id;
    });
    if (envios.any((op) => op['erro'] != null)) {
      return 'Sua última corrida está salva no aparelho. O envio dessa corrida precisa de revisão.';
    }
    if (envios.isNotEmpty) {
      return 'Sua última corrida está salva no aparelho e aguarda sincronização.';
    }
    final estado = ServicoArmazenamento.estadoSync.value;
    return estado.conta == _conta &&
            estado.ultimaSincronizacao != null &&
            estado.aviso == null &&
            !estado.sincronizando
        ? 'Sua última atividade aparece no histórico e não encontrei envio de corrida pendente para ela.'
        : 'Sua última atividade aparece no histórico. Não tenho confirmação recente do servidor para essa corrida.';
  }

  Future<void> _abrirStri({bool manual = false}) async {
    if (_striAberto) return;
    _striAberto = true;
    final conta = _conta;
    unawaited(_dispensarDicaStri());
    try {
      final destino = await showModalBottomSheet<DestinoStri>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        clipBehavior: Clip.antiAlias,
        builder: (_) => FractionallySizedBox(
          heightFactor: .94,
          child: TelaStri(
            abrirManual: manual,
            conta: conta,
            contexto: (pergunta) async {
              if (ServicoArmazenamento.contaAtual != conta) {
                return const ContextoStri();
              }
              final resposta = await _contextoStri(pergunta);
              return ServicoArmazenamento.contaAtual == conta
                  ? resposta
                  : const ContextoStri();
            },
          ),
        ),
      );
      if (destino != null &&
          mounted &&
          ServicoArmazenamento.contaAtual == conta) {
        await _abrirDestinoStri(destino);
      }
    } finally {
      _striAberto = false;
    }
  }

  Future<void> _abrirDestinoStri(DestinoStri destino) async {
    if (_minhaContaAberta &&
        const {
          DestinoStri.inicio,
          DestinoStri.feed,
          DestinoStri.duelos,
          DestinoStri.ranking,
          DestinoStri.perfil,
        }.contains(destino)) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    final dados = _dados;
    Future<void> abrir(Widget tela) => Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => tela));
    switch (destino) {
      case DestinoStri.inicio:
      case DestinoStri.feed:
        _selecionarAba(0);
      case DestinoStri.corrida:
        await _escolherTreino();
      case DestinoStri.semana:
        await _abrirSemana();
      case DestinoStri.atividades:
        await _minhasAtividades();
      case DestinoStri.planilhas:
        await _abrirPlanilhas();
      case DestinoStri.proximoTreino:
        if (!_contaObrigatoria()) return;
        var proximo = _proximoTreino;
        try {
          final planos = await ServicoPlanilhas(
            _conta,
          ).listar(apenasLocal: true).timeout(const Duration(seconds: 3));
          final ativo = planos.where((p) => !p.encerrado).firstOrNull;
          proximo = ativo?.proximo(DateTime.now());
        } catch (_) {
          // Quando a consulta local falha, use a sessão já carregada no aplicativo.
        }
        if (mounted && ServicoArmazenamento.contaAtual == _conta) {
          await _abrirPlanilhas(sessao: proximo?.id);
        }
      case DestinoStri.duelos:
        _selecionarAba(2);
      case DestinoStri.criarDuelo:
        await _novoDuelo();
      case DestinoStri.historicoDuelos:
        if (_contaObrigatoria()) await abrir(HistoricoDuelos(user: _conta));
      case DestinoStri.clas:
        await _abrirClas();
      case DestinoStri.criarCla:
        await _novaEquipe();
      case DestinoStri.ranking:
        _selecionarAba(3);
      case DestinoStri.perfil:
        _selecionarAba(5);
      case DestinoStri.editarPerfil:
        await _editar();
      case DestinoStri.amigos:
        _abrirAmigos();
      case DestinoStri.patentes:
        if (dados == null) {
          _toast('O progresso do perfil ainda está carregando.');
        } else {
          await abrir(
            HierarquiaPatentes(progressao: ProgressaoCorrida.fromMap(dados)),
          );
        }
      case DestinoStri.trofeus:
        final locais = _guest
            ? itensLocaisEstanteStrider(_trofeusLocais())
            : null;
        await abrir(
          TelaEstanteTrofeus(
            itensIniciais: locais,
            carregar: () async =>
                locais ?? await carregarEstanteStrider(ServicoFeed(), _conta),
          ),
        );
      case DestinoStri.molduras:
        await abrir(const TelaMolduras(somenteInventario: true));
      case DestinoStri.loja:
        await _abrirStore();
      case DestinoStri.planos:
        await _abrirPlanosPro();
      case DestinoStri.notificacoes:
        if (_contaObrigatoria()) await abrir(const TelaNotificacoes());
      case DestinoStri.configuracoes:
        if (dados == null) {
          _toast(
            'As configurações estarão disponíveis quando o perfil carregar.',
          );
        } else {
          _configPerfil(dados);
        }
      case DestinoStri.dadosFisicos:
        if (_contaObrigatoria() && dados != null) {
          await abrir(
            TelaDadosFisicos(inicial: DadosFisicos.fromMap(dados['fisico'])),
          );
          if (mounted) await _refresh();
        }
      case DestinoStri.privacidade:
        await abrir(const TelaPrivacidade());
      case DestinoStri.login:
        if (_guest) {
          _contaObrigatoria();
        } else if (dados != null) {
          _configPerfil(dados);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _dados;
    const margemAcoes = 5.0;
    const margemTitulo = 4.0;
    final larguraTela = MediaQuery.sizeOf(context).width;
    final compacto = larguraTela < 360;
    final larguraLogo = compacto ? 74.0 : 92.0;
    final larguraStri = compacto ? 35.0 : 40.0;
    // Reserva metade da largura do logo à direita para mantê-lo centralizado.
    final espacoAcoes =
        (larguraTela - larguraLogo) / 2 - margemAcoes - margemTitulo;
    final larguraAcao = ((espacoAcoes - larguraStri) / 2).clamp(34.0, 48.0);
    final dica = _mostrarDicaStri
        ? DicaStri(
            onAbrir: _abrirStri,
            onDispensar: _dispensarDicaStri,
            temSino: !_guest,
          )
        : null;
    return PopScope(
      canPop: !_excluindoConta,
      child: AbsorbPointer(
        absorbing: _excluindoConta,
        child: Scaffold(
          extendBody: true,
          appBar: AppBar(
            leadingWidth: _aba == 0 ? 64 : null,
            leading: _aba == 0 && d != null
                ? Center(
                    child: Semantics(
                      button: true,
                      label: mensagemStrider(context, 'Minha conta'),
                      child: Tooltip(
                        message: mensagemStrider(context, 'Minha conta'),
                        child: InkWell(
                          onTap: _abrirMinhaConta,
                          customBorder: const CircleBorder(),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: StriderAvatar(
                              avatar: d['avatar'] as String,
                              radius: 19,
                              frameId: d['molduraEquipada'] as String?,
                              prestigio: (d['prestigio'] as num?)?.toInt() ?? 0,
                              seloPrestigio3D: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : const Center(child: EmblemaBoasVindas(size: 32)),
            centerTitle: true,
            titleSpacing: margemTitulo,
            title: Image.asset(
              'assets/brand/strider-wordmark.png',
              width: _aba == 0 ? larguraLogo : 92,
              height: 24,
              fit: BoxFit.contain,
              semanticLabel: 'Strider',
            ),
            actions: [
              if (_aba == 5) ...[
                IconButton(
                  tooltip: mensagemStrider(context, 'Buscar corredores'),
                  onPressed: _abrirAmigos,
                  icon: const Icon(Icons.person_search_outlined),
                ),
                IconButton(
                  tooltip: mensagemStrider(context, 'Configurações'),
                  onPressed: d == null ? null : () => _configPerfil(d),
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
              if (_aba == 0)
                Padding(
                  padding: const EdgeInsets.only(right: margemAcoes),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _acaoCircularInicio(
                        larguraAcao,
                        IconeLojaDestaque(onPressed: _abrirStore),
                      ),
                      SizedBox(
                        width: larguraStri,
                        child: IconButton(
                          tooltip: mensagemStrider(context, 'Fale com o Stri'),
                          onPressed: _abrirStri,
                          padding: EdgeInsets.zero,
                          icon: const AvatarStri(mostrarBorda: false),
                        ),
                      ),
                      if (!_guest)
                        _acaoCircularInicio(
                          larguraAcao,
                          SinoNotificacoes(key: ValueKey(_social.uid)),
                        ),
                    ],
                  ),
                ),
            ],
            bottom: PreferredSize(
              preferredSize: Size.fromHeight(_aba == 0 ? 29 : 28),
              child: ValueListenableBuilder<EstadoSincronizacao>(
                valueListenable: ServicoArmazenamento.estadoSync,
                builder: (context, s, _) => Container(
                  padding: const EdgeInsets.only(bottom: 8),
                  alignment: Alignment.bottomCenter,
                  decoration: _aba == 0
                      ? const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: Color(0x24FFFFFF)),
                          ),
                        )
                      : null,
                  child: TextoStrider(
                    _guest
                        ? 'Visitante · salvo neste aparelho'
                        : s.sincronizando
                        ? 'Sincronizando…'
                        : s.rejeitados > 0
                        ? 'Há operações para revisão'
                        : s.aviso != null
                        ? 'Offline · salvo neste aparelho'
                        : s.pendentes > 0
                        ? mensagemStrider(context, '{count} envios pendentes', {
                            'count': s.pendentes,
                          })
                        : 'Dados sincronizados',
                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                  ),
                ),
              ),
            ),
          ),
          body: Builder(
            builder: (bodyContext) {
              final margemBarra = MediaQuery.paddingOf(bodyContext).bottom;
              return _aba == 0 && !_guest
                  ? TelaFeed(
                      key: ValueKey(_social.uid),
                      embedded: true,
                      introducao: dica,
                    )
                  : _aba == 3 && !_guest
                  ? const TelaRanking(embedded: true)
                  : _aba == 2 && !_guest && _mostraDesafios
                  ? Column(
                      children: [
                        _abasArena(),
                        Expanded(
                          child: CatalogoDesafios(margem: margemBarra + 42),
                        ),
                      ],
                    )
                  : _loading
                  ? const Center(child: CircularProgressIndicator())
                  : d == null
                  ? Center(
                      child: TextButton(
                        onPressed: _refresh,
                        child: Text(_error ?? 'Tentar novamente'),
                      ),
                    )
                  : _aba == 5
                  ? _perfil(d, margemInferior: margemBarra + 38)
                  : RefreshIndicator(
                      onRefresh: _refresh,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          22,
                          18,
                          22,
                          margemBarra + 42,
                        ),
                        children: [
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: StriderUI.emphasis,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ...(switch (_aba) {
                            0 => [
                              if (dica != null) ...[
                                dica,
                                const SizedBox(height: 16),
                              ],
                              const Padding(
                                padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
                                child: TextoStrider(
                                  'Feed',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                                child: TextoStrider(
                                  'Entre na sua conta para ver as publicações.',
                                  style: TextStyle(color: StriderUI.secondary),
                                ),
                              ),
                              FilledButton(
                                onPressed: _contaObrigatoria,
                                child: const TextoStrider('Entrar'),
                              ),
                            ],
                            _ => [if (!_guest) _abasArena(), ..._arena()],
                          }).map(
                            (child) => _aba == 0
                                ? SuperficiesSemContorno(child: child)
                                : child,
                          ),
                        ],
                      ),
                    );
            },
          ),
          floatingActionButton: StriderBotaoCorrida(onPressed: _escolherTreino),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerDocked,
          bottomNavigationBar: _guest
              ? StriderBottomBar(
                  selectedIndex: _aba,
                  onDestinationSelected: _selecionarAba,
                )
              : BarraAbasComContadores(
                  key: ValueKey(_conta),
                  conta: _conta,
                  servico: _contadoresAbas,
                  clasAbertos: _clasAbertos,
                  indice: _aba,
                  onSelecionar: _selecionarAba,
                ),
        ),
      ),
    );
  }

  Widget _acaoCircularInicio(double largura, Widget acao) => SizedBox(
    width: largura,
    child: Center(
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(
            fixedSize: Size.square(largura - 4),
            iconSize: largura >= 46 ? 26 : 24,
            minimumSize: Size.zero,
            padding: EdgeInsets.zero,
            backgroundColor: const Color(0xFF222222),
            side: const BorderSide(color: Color(0x42FFFFFF)),
            shape: const CircleBorder(),
          ),
        ),
        child: acao,
      ),
    ),
  );

  void _selecionarAba(int indice) {
    if (_guest && indice == 3) {
      _contaObrigatoria();
      return;
    }
    setState(() {
      if (indice == 5 && _aba != 5) _abaPerfil = _AbaPerfil.progresso;
      if (indice == 2) _mostraDesafios = false;
      _aba = indice;
      if (indice != 0) _mostrarDicaStri = false;
    });
    if (indice == 0) unawaited(_prepararDicaStri());
  }

  Future<void> _atalhoAmigos() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ConviteAmigosSheet(onCompartilhar: _compartilharApp),
    );
    if (!mounted) return;
    if (result == 'amigos') {
      _abrirAmigos();
    }
  }

  Future<void> _compartilharApp(BuildContext origin) async {
    final nome = (_dados?['nome'] as String?)?.trim();
    final apresentacao = nome == null || nome.isEmpty
        ? ''
        : 'Procure por $nome em Encontrar corredores. ';
    final box = origin.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        text:
            'Vem correr comigo no Strider! 🏃⚡ $apresentacao'
            'Vamos conquistar novos quilômetros juntos.\n'
            'https://play.google.com/store/apps/details?id=com.felipegouvea.strider',
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  void _abrirAmigos() {
    if (!_contaObrigatoria()) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const TelaAmigos()),
    );
  }

  Future<void> _abrirSemana() => Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => DetalhesSemana(corridas: _corridas)),
  );

  Widget _resumoSemana({bool comGrafico = false}) {
    final inicio = inicioPeriodoCorridas(DateTime.now(), false);
    final primeiroDia = DateTime(
      inicio.year,
      inicio.month,
      inicio.day - (comGrafico ? 49 : 0),
    );
    final fim = DateTime(inicio.year, inicio.month, inicio.day + 7);
    final corridas = filtrarCorridasPeriodo(_corridas, primeiroDia, fim);
    final faixas = agruparEvolucao(
      corridas,
      inicio: primeiroDia,
      fim: fim,
      mensal: true,
    );
    final semana = faixas.last;
    final estiloValor = comGrafico
        ? StriderUI.number.copyWith(fontSize: 20)
        : null;
    return ToqueStrider(
      radius: 24,
      onTap: _abrirSemana,
      child: PremiumCard(
        borderColor: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.insights_outlined, color: StriderUI.activeText),
                SizedBox(width: 10),
                Expanded(
                  child: TextoStrider(
                    'Sua semana',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                Icon(Icons.chevron_right),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 20,
              runSpacing: 12,
              children: [
                Metrica(
                  '${semana.km.toStringAsFixed(1)} km',
                  'Distância',
                  estiloValor: estiloValor,
                ),
                Metrica(
                  '${semana.corridas.length}',
                  'Corridas',
                  estiloValor: estiloValor,
                ),
                Metrica(
                  tempoAtivo(semana.segundos),
                  comGrafico ? 'Tempo ativo' : 'Tempo em movimento',
                  estiloValor: estiloValor,
                ),
              ],
            ),
            if (comGrafico) ...[
              const SizedBox(height: 14),
              GraficoDistanciaSemanal(semanas: faixas),
              const Divider(height: 20),
              const TextoStrider(
                'Ver evolução',
                style: TextStyle(
                  color: StriderUI.activeText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _abrirClas() async {
    if (_clasAbertos.value) return;
    _clasAbertos.value = true;
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const TextoStrider('Clãs')),
            body: RefreshIndicator(
              onRefresh: _refresh,
              child: ValueListenableBuilder(
                valueListenable: _listaClas,
                builder: (context, clas, _) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 32),
                  children: _grupos(
                    context,
                    clas.where((cla) => cla['joined'] == true).toList(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    } finally {
      if (mounted) _clasAbertos.value = false;
    }
  }

  List<Widget> _grupos(
    BuildContext context,
    List<Map<String, dynamic>> clas,
  ) => [
    FilledButton.icon(
      onPressed: _novaEquipe,
      icon: const Icon(Icons.add),
      label: const TextoStrider('CRIAR CLÃ'),
    ),
    const SizedBox(height: 8),
    OutlinedButton.icon(
      onPressed: _explorarClas,
      style: OutlinedButton.styleFrom(side: BorderSide.none),
      icon: const Icon(Icons.explore_outlined, color: StriderUI.activeText),
      label: const TextoStrider('Explorar clãs'),
    ),
    const SizedBox(height: 8),
    ItemMinhaConta(
      titulo: 'Placar de clãs',
      icone: Icons.leaderboard_outlined,
      onTap: () {
        if (!_contaObrigatoria()) return;
        Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => const TelaRanking(soClas: true)),
        );
      },
    ),
    const SizedBox(height: 16),
    if (clas.isEmpty)
      const PremiumCard(
        borderColor: Colors.transparent,
        child: TextoStrider('Você ainda não faz parte de um clã.'),
      )
    else
      const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: TextoStrider(
          'Meus clãs',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    ...clas.map(
      (c) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: PremiumCard(
          accent: c['frame'] == 'Cyber'
              ? StriderUI.secondary
              : StriderUI.primary,
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: AvatarClan(
                  clan: c,
                  cor: StriderUI.corMoldura(c['frame'] as String?),
                ),
                title: Text(
                  c['name'] as String,
                  style: const TextStyle(
                    fontFamily: StriderUI.font,
                    fontFeatures: [FontFeature.tabularFigures()],
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LotacaoClanTexto(clan: c, compacto: true),
                    Text(
                      '${c['owner_name']}',
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => TelaClan(clan: c)),
                  );
                  _refresh();
                },
              ),
              if (LotacaoClan.fromMap(c).cheio) const AvisoClanLotado(),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        if (!_contaObrigatoria()) return;
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => TelaClan(clan: c)),
                        );
                        _refresh();
                      },
                      child: const TextoStrider('VER PLACAR'),
                    ),
                  ),
                  IconButton(
                    onPressed: !LotacaoClan.fromMap(c).podeEntrar
                        ? null
                        : () => compartilharConvite(
                            context,
                            clan: c['id'] as String,
                          ),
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
  bool _meuDuelo(Map<String, dynamic> d) {
    final uid = _social.uid;
    return uid != null &&
        (ladoDaContaNoDuelo(d, uid) != null ||
            d['invited_user'] == uid ||
            _clans.any(
              (c) =>
                  c['joined'] == true &&
                  (c['id'] == d['creator_clan'] ||
                      c['id'] == d['opponent_clan']),
            ));
  }

  List<Map<String, dynamic>> get _duelosExibidos {
    return _duels.where((d) {
      if (_arenaFiltro == 'open') {
        return d['status'] == 'open' &&
            DateTime.parse(d['ends_at'] as String).isAfter(DateTime.now());
      }
      if (_arenaFiltro == 'mine') {
        return _meuDuelo(d);
      }
      return true;
    }).toList();
  }

  Widget _abasArena() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ChoiceChip(
          label: const Text('Duelos'),
          selected: !_mostraDesafios,
          onSelected: (_) => setState(() => _mostraDesafios = false),
        ),
        const SizedBox(width: 10),
        ChoiceChip(
          label: const Text('Desafios'),
          selected: _mostraDesafios,
          onSelected: (_) => setState(() => _mostraDesafios = true),
        ),
      ],
    ),
  );

  List<Widget> _arena() => [
    const TextoStrider(
      'A RUA É\nSUA ARENA.',
      style: TextStyle(
        fontFamily: StriderUI.font,
        fontFeatures: [FontFeature.tabularFigures()],
        fontSize: 38,
        height: 1.05,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.5,
      ),
    ),
    const SizedBox(height: 12),
    const TextoStrider(
      'Quem aceita primeiro garante o confronto.',
      style: TextStyle(color: StriderUI.secondary),
    ),
    const SizedBox(height: 24),
    FilledButton.icon(
      onPressed: _novoDuelo,
      icon: const Icon(Icons.bolt),
      label: const TextoStrider('LANÇAR DESAFIO'),
    ),
    const SizedBox(height: 20),
    ArenaConvitesCard(
      onConvidar: _convidarNoStrider,
      onGerarLink: _enviarLinkDuelo,
    ),
    const SizedBox(height: 24),
    TextButton.icon(
      onPressed: () => _abrirDestinoStri(DestinoStri.historicoDuelos),
      icon: const Icon(
        Icons.history_rounded,
        color: StriderUI.activeText,
        size: 19,
      ),
      label: const TextoStrider('Histórico de Duelos'),
    ),
    FiltrosDuelos(
      valor: _arenaFiltro,
      onChanged: (value) => setState(() => _arenaFiltro = value),
    ),
    const SizedBox(height: 16),
    if (_duelosExibidos.isEmpty)
      const PremiumCard(
        borderColor: Colors.transparent,
        child: TextoStrider(
          'Sua próxima disputa começa aqui. Publique um desafio aberto.',
        ),
      ),
    ..._duelosExibidos.map(
      (d) => Padding(
        key: ValueKey(d['id']),
        padding: const EdgeInsets.only(bottom: 16),
        child: DueloDeslizavel(
          duelo: d,
          conta:
              _meuDuelo(d) &&
                  (d['status'] != 'open' ||
                      d['creator_id'] == _social.uid ||
                      d['invited_user'] == _social.uid)
              ? _social.uid
              : null,
          onExcluido: () {
            setState(() => _duels.removeWhere((v) => v['id'] == d['id']));
          },
          child: ToqueStrider(
            radius: 24,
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
              borderColor: Colors.transparent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        d['creator_clan'] == null ? '1 × 1' : 'CLÃ × CLÃ',
                        style: const TextStyle(
                          fontFamily: StriderUI.font,
                          fontFeatures: [FontFeature.tabularFigures()],
                          color: StriderUI.secondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                          letterSpacing: 2,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        d['invitation_status'] == 'pending' &&
                                d['status'] == 'open'
                            ? 'CONVITE PRIVADO'
                            : d['invitation_status'] == 'declined'
                            ? 'RECUSADO'
                            : d['status'] == 'open'
                            ? 'VAGA ABERTA'
                            : d['status'] == 'active'
                            ? 'EM DISPUTA'
                            : d['status'] == 'draw'
                            ? 'EMPATE'
                            : d['status'] == 'finished'
                            ? 'ENCERRADO'
                            : 'CANCELADO',
                        style: const TextStyle(
                          color: StriderUI.secondary,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ArenaDueloCard(duelo: d, compacto: true),
                  if (d['creator_id'] != _social.uid) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: BotaoAmizadeDuelo(
                        relacao: _amizades[d['creator_id']] ?? 'none',
                        ocupado: _amigosOcupados.contains(d['creator_id']),
                        onPressed: () => _amizadeDuelo(d),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  ];
  void _selecionarAbaPerfil(_AbaPerfil aba) {
    if (aba == _abaPerfil) return;
    FocusScope.of(context).unfocus();
    final ancora = _inicioAbasPerfil.currentContext?.findRenderObject();
    if (ancora != null && _rolagemPerfil.hasClients) {
      final inicio = RenderAbstractViewport.of(
        ancora,
      ).getOffsetToReveal(ancora, 0).offset;
      if (_rolagemPerfil.offset > inicio) _rolagemPerfil.jumpTo(inicio);
    }
    setState(() => _abaPerfil = aba);
  }

  void _mostrarPatentePerfil() {
    _selecionarAbaPerfil(_AbaPerfil.progresso);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final painel = _painelPatentePerfil.currentContext;
      if (painel == null) return;
      Scrollable.ensureVisible(
        painel,
        alignment: .3,
        duration: reduzirAnimacoes(painel)
            ? Duration.zero
            : const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  Widget _perfil(Map<String, dynamic> d, {required double margemInferior}) {
    final progressao = ProgressaoCorrida.fromMap(d);
    const margem = EdgeInsets.symmetric(horizontal: 18);
    return SuperficiesSemContorno(
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          controller: _rolagemPerfil,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              sliver: SliverToBoxAdapter(
                child: Column(children: _cabecalhoPerfil(d, progressao)),
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(key: _inicioAbasPerfil)),
            PinnedHeaderSliver(
              child: Material(
                color: StriderUI.bg,
                child: Padding(
                  padding: margem,
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final aba in _AbaPerfil.values)
                          Expanded(child: _botaoAbaPerfil(aba)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(18, 12, 18, margemInferior),
              sliver: switch (_abaPerfil) {
                _AbaPerfil.progresso => SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _resumoSemana(comGrafico: true),
                      const SizedBox(height: 12),
                      PainelPatente(
                        key: _painelPatentePerfil,
                        compacto: true,
                        onAbrir: () => _abrirDestinoStri(DestinoStri.patentes),
                        progressao: progressao,
                        corridas: (d['corridas'] as num).toInt(),
                        ocupado: _prestigiando,
                        onPrestigio: _ativarPrestigio,
                      ),
                    ],
                  ),
                ),
                _AbaPerfil.atividades => HistoricoEstatisticas(
                  minhasAtividades: true,
                  dadosEmbutidos: (
                    corridas: _corridas,
                    perfil: d,
                    atualizar: _local,
                  ),
                  onPublicar: _guest ? null : _publicarCorrida,
                ),
                _AbaPerfil.trofeus => SliverToBoxAdapter(
                  child: _conteudoTrofeus(),
                ),
                _AbaPerfil.mais => SliverToBoxAdapter(child: _maisPerfil()),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _botaoAbaPerfil(_AbaPerfil aba) {
    final selecionada = aba == _abaPerfil;
    final cor = selecionada ? StriderUI.activeText : StriderUI.secondary;
    return Semantics(
      selected: selecionada,
      button: true,
      child: InkWell(
        onTap: () => _selecionarAbaPerfil(aba),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selecionada ? StriderUI.activeText : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(aba.icone, color: cor, size: 22),
                  const SizedBox(height: 3),
                  TextoStrider(
                    aba.titulo,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: cor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _cabecalhoPerfil(
    Map<String, dynamic> d,
    ProgressaoCorrida progressao,
  ) => [
    if (_error != null)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          _error!,
          style: const TextStyle(color: StriderUI.emphasis, fontSize: 11),
        ),
      ),
    Row(
      children: [
        GestureDetector(
          onTap: () => ampliarAvatar(
            context,
            avatar: d['avatar'] as String,
            frame: d['molduraEquipada'] as String?,
            prestige: progressao.prestigio,
            seloPrestigio3D: true,
          ),
          child: _avatarComSeloPro(
            StriderAvatar(
              avatar: d['avatar'] as String,
              prestigio: progressao.prestigio,
              seloPrestigio3D: true,
              frameId: d['molduraEquipada'] as String?,
              radius: 30,
              story: _temStory(_social.uid),
              aroPerfil: true,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      d['nome'] as String,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip:
                        '${mensagemStrider(context, 'Patente e progresso')} · ${mensagemStrider(context, progressao.patente)}',
                    onPressed: _mostrarPatentePerfil,
                    icon: EmblemaProgressao.patente(
                      progressao.patenteAtual,
                      tamanho: 27,
                    ),
                  ),
                ],
              ),
              Text(
                mensagemStrider(context, '{count} atividades', {
                  'count': _corridas.length,
                }),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (progressao.prestigio > 0)
                TextoPrestigioPerfil(nivel: progressao.prestigio),
            ],
          ),
        ),
      ],
    ),
    const SizedBox(height: 14),
    if (!_guest)
      ContadoresRede(
        perfil: _perfilRede,
        onAbrir: (scope) async {
          await Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => TelaAmigos(escopo: scope)),
          );
          if (mounted) await _carregarAmizades();
        },
      ),
    const SizedBox(height: 12),
    Row(
      children: [
        Expanded(
          child: BotaoRelevo(
            onTap: _editar,
            visualPerfil: true,
            child: const AcaoVisualPerfil(
              icone: Icons.edit_outlined,
              titulo: 'Editar perfil',
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: BotaoRelevo(
            onTap: _guest ? null : () => _compartilharPerfil(context),
            visualPerfil: true,
            child: const AcaoVisualPerfil(
              icone: Icons.ios_share,
              titulo: 'Compartilhar perfil',
            ),
          ),
        ),
      ],
    ),
    _convitePro(d['nome'] as String, padding: const EdgeInsets.only(top: 12)),
  ];

  Widget _maisPerfil() => PremiumCard(
    borderColor: Colors.transparent,
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        ItemMinhaConta(
          titulo: 'Planilhas Strider',
          icone: Icons.calendar_month_outlined,
          onTap: () => _abrirPlanilhas(agenda: true),
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
        ItemMinhaConta(
          titulo: 'Recordes pessoais',
          icone: Icons.military_tech_outlined,
          onTap: _meusRecordes,
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
        ItemMinhaConta(
          titulo: 'Minhas molduras',
          icone: Icons.filter_frames_outlined,
          onTap: () => _abrirDestinoStri(DestinoStri.molduras),
        ),
        const Divider(height: 1, indent: 16, endIndent: 16),
        ItemMinhaConta(
          titulo: 'Clãs',
          icone: Icons.shield_outlined,
          onTap: _abrirClas,
        ),
      ],
    ),
  );

  Widget _avatarComSeloPro(Widget avatar) => ValueListenableBuilder(
    valueListenable: _beneficiosPro,
    child: avatar,
    builder: (context, beneficios, avatar) {
      if (beneficios == null || !beneficios.plano.pro) return avatar!;
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            avatar!,
            Positioned(
              bottom: -6,
              child: SeloProMinhaConta(
                plano: beneficios.plano.nome.toUpperCase(),
              ),
            ),
          ],
        ),
      );
    },
  );

  Future<void> _compartilharPerfil(BuildContext origin) async {
    final box = origin.findRenderObject() as RenderBox;
    await SharePlus.instance.share(
      ShareParams(
        text:
            'Meu perfil no Strider: https://kmocmybjhlcqxwujfbsq.supabase.co/functions/v1/strider-public/invite?profile=$_conta',
        sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  bool _minhaContaAberta = false;

  Future<void> _abrirMinhaConta() async {
    if (_dados == null || _minhaContaAberta) return;
    _minhaContaAberta = true;
    unawaited(_atualizarBeneficiosPro());
    try {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (pageContext) => StatefulBuilder(
            builder: (pageContext, atualizar) {
              final d = _dados!;
              Future<void> acao(FutureOr<void> Function() executar) async {
                await executar();
                if (mounted && pageContext.mounted) await _local();
                if (pageContext.mounted) atualizar(() {});
              }

              Future<void> abrir(Widget tela) async {
                await Navigator.of(
                  pageContext,
                ).push(MaterialPageRoute<void>(builder: (_) => tela));
                if (mounted) await _local();
              }

              Widget item(
                String titulo,
                IconData icone,
                FutureOr<void> Function() executar, {
                Widget? leading,
              }) => ItemMinhaConta(
                titulo: titulo,
                icone: icone,
                leading: leading,
                onTap: () => acao(executar),
              );
              Future<void> destino(DestinoStri d) => _abrirDestinoStri(d);
              return Scaffold(
                appBar: AppBar(
                  title: const TextoStrider('Minha conta'),
                  centerTitle: true,
                ),
                body: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                  children: [
                    Center(
                      child: Semantics(
                        button: true,
                        label: mensagemStrider(
                          pageContext,
                          'Ampliar foto de perfil',
                        ),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => ampliarAvatar(
                            pageContext,
                            avatar: d['avatar'] as String,
                            frame: d['molduraEquipada'] as String?,
                            prestige: (d['prestigio'] as num?)?.toInt() ?? 0,
                            seloPrestigio3D: true,
                          ),
                          child: _avatarComSeloPro(
                            StriderAvatar(
                              avatar: d['avatar'] as String,
                              radius: 48,
                              frameId: d['molduraEquipada'] as String?,
                              prestigio: (d['prestigio'] as num?)?.toInt() ?? 0,
                              seloPrestigio3D: true,
                              aroPerfil: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      d['nome'] as String,
                      textAlign: TextAlign.center,
                      style: Theme.of(pageContext).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    const TextoStrider(
                      'Corredor Strider',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: StriderUI.secondary),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: BotaoRelevo(
                            visualPerfil: true,
                            onTap: () => acao(_editar),
                            child: const AcaoVisualPerfil(
                              icone: Icons.edit_outlined,
                              titulo: 'Editar perfil',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: BotaoRelevo(
                            visualPerfil: true,
                            onTap: _guest
                                ? null
                                : () => _compartilharPerfil(pageContext),
                            child: const AcaoVisualPerfil(
                              icone: Icons.ios_share,
                              titulo: 'Compartilhar perfil',
                            ),
                          ),
                        ),
                      ],
                    ),
                    _convitePro(
                      d['nome'] as String,
                      padding: const EdgeInsets.only(top: 12),
                    ),
                    const SizedBox(height: 16),
                    _resumoSemana(),
                    GrupoMinhaConta(
                      titulo: 'MEUS TREINOS',
                      children: [
                        item(
                          'Planilhas Strider',
                          Icons.calendar_month_outlined,
                          () => _abrirPlanilhas(agenda: true),
                        ),
                        item(
                          'Minhas atividades',
                          Icons.directions_run,
                          _minhasAtividades,
                        ),
                        item(
                          'Recordes pessoais',
                          Icons.military_tech_outlined,
                          _meusRecordes,
                        ),
                        item(
                          'Estatísticas e evolução',
                          Icons.show_chart,
                          _historico,
                        ),
                        item(
                          'Patente e progresso',
                          Icons.military_tech_outlined,
                          () => destino(DestinoStri.patentes),
                        ),
                      ],
                    ),
                    GrupoMinhaConta(
                      titulo: 'COMUNIDADE',
                      children: [
                        item(
                          'Encontrar amigos',
                          Icons.people_outline,
                          _atalhoAmigos,
                        ),
                        item('Meu clã', Icons.shield_outlined, _abrirClas),
                      ],
                    ),
                    GrupoMinhaConta(
                      titulo: 'CONQUISTAS E ITENS',
                      children: [
                        item(
                          'Troféus',
                          Icons.emoji_events_outlined,
                          _meusTrofeus,
                        ),
                        const ItemMinhaConta(
                          titulo: 'Meus tênis',
                          icone: Icons.directions_run,
                          emBreve: true,
                        ),
                        item(
                          'Minhas molduras',
                          Icons.filter_frames_outlined,
                          () => abrir(
                            const TelaMolduras(somenteInventario: true),
                          ),
                        ),
                      ],
                    ),
                    GrupoMinhaConta(
                      titulo: 'LOJA E PLANOS',
                      children: [
                        item(
                          'Loja Strider',
                          Icons.shopping_bag_outlined,
                          _abrirStore,
                        ),
                        item(
                          'Loja de molduras',
                          Icons.filter_frames_outlined,
                          () => abrir(const TelaMolduras(exclusivas: true)),
                        ),
                        item(
                          'Planos Pro',
                          Icons.workspace_premium_outlined,
                          () => destino(DestinoStri.planos),
                        ),
                        item('Restaurar compras', Icons.restore, () async {
                          try {
                            await GatewayRevenueCat.instance.restaurar();
                            await GatewayRevenueCat.instance.atualizar();
                            if (mounted) {
                              _toast(
                                'Restauração enviada. Os benefícios aparecem após a confirmação do servidor.',
                              );
                            }
                          } catch (_) {
                            if (mounted) {
                              _toast(
                                'Não foi possível restaurar as compras. Tente novamente.',
                              );
                            }
                          }
                        }),
                      ],
                    ),
                    GrupoMinhaConta(
                      titulo: 'AJUDA',
                      children: [
                        item(
                          'Fale com o Stri',
                          Icons.help_outline,
                          _abrirStri,
                          leading: const AvatarStri(tamanho: 30),
                        ),
                        item(
                          'Manual do Strider',
                          Icons.menu_book_outlined,
                          () => _abrirStri(manual: true),
                        ),
                      ],
                    ),
                    PreferenciasMinhaConta(
                      conectado: !_guest,
                      onNotificacoes: () => destino(DestinoStri.notificacoes),
                      onDadosFisicos: () => abrir(
                        TelaDadosFisicos(
                          inicial: DadosFisicos.fromMap(d['fisico']),
                        ),
                      ),
                    ),
                    ConfiguracoesConta(
                      compacto: true,
                      conectado: !_guest,
                      onExcluir: _excluirConta,
                      onSair: _sairConta,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
    } finally {
      _minhaContaAberta = false;
    }
  }

  void _configPerfil(Map<String, dynamic> d) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const TextoStrider('Configurações')),
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const AcessoIdioma(),
              const SizedBox(height: 16),
              if (!_guest) ...[
                const TextoStrider(
                  'PERFIL & DADOS',
                  style: TextStyle(
                    fontFamily: StriderUI.font,
                    fontFeatures: [FontFeature.tabularFigures()],
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.3,
                  ),
                ),
                const SizedBox(height: 12),
                PremiumCard(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: ListTile(
                    leading: const BadgeRelevo(
                      child: Icon(
                        Icons.monitor_weight_outlined,
                        color: StriderUI.activeText,
                      ),
                    ),
                    title: const TextoStrider('Meus dados físicos'),
                    subtitle: const TextoStrider(
                      'Peso, altura, idade e gênero · privado',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute<bool>(
                          builder: (_) => TelaDadosFisicos(
                            inicial: DadosFisicos.fromMap(d['fisico']),
                          ),
                        ),
                      );
                      if (mounted) await _refresh();
                    },
                  ),
                ),
              ],
              ConfiguracoesConta(
                conectado: !_guest,
                onExcluir: _excluirConta,
                onSair: _sairConta,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _historico() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const HistoricoEstatisticas()),
    );
    if (mounted) await _local();
  }

  Future<void> _meusRecordes() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const TelaRecordesPessoais()),
    );
  }

  Widget _conteudoTrofeus() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PremiumCard(
        padding: EdgeInsets.zero,
        borderColor: Colors.transparent,
        child: ItemMinhaConta(
          titulo: 'Estante de troféus',
          icone: Icons.emoji_events_outlined,
          onTap: () => _abrirDestinoStri(DestinoStri.trofeus),
        ),
      ),
      if (!_guest)
        ItemMinhaConta(
          titulo: 'Desafios',
          icone: Icons.workspace_premium_outlined,
          onTap: () => abrirCatalogoDesafios(context, medalhas: true),
        ),
      const SizedBox(height: 18),
      TelaConquistas(
        embedded: true,
        visitante: _guest,
        localItems: _guest ? _trofeusLocais() : null,
      ),
    ],
  );

  Future<void> _meusTrofeus() => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const TextoStrider('Troféus')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: _conteudoTrofeus(),
        ),
      ),
    ),
  );

  Future<void> _minhasAtividades() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => HistoricoEstatisticas(
          minhasAtividades: true,
          onPublicar: _guest ? null : _publicarCorrida,
        ),
      ),
    );
    if (mounted) await _local();
  }

  void _publicarCorrida(String id) {
    Navigator.push(
      context,
      MaterialPageRoute<bool>(builder: (_) => TelaPublicarCorrida(runId: id)),
    );
  }

  Future<void> _sairConta() async {
    if (_guest) {
      _contaObrigatoria();
      return;
    }
    try {
      await ServicoPush.desativar();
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
      builder: (_) => FractionallySizedBox(
        heightFactor: .92,
        child: TelaStore(
          onPlanilhas: () async {
            Navigator.of(context).pop();
            await _abrirPlanilhas();
          },
        ),
      ),
    );
    if (mounted) {
      if (_beneficiosPro.value != null) unawaited(_atualizarBeneficiosPro());
      _refresh();
    }
  }

  List<Map<String, dynamic>> _trofeusLocais() {
    double maior = 0, melhor = 0;
    for (final r in _corridas) {
      if (!ModalidadeAtividade.doRegistro(r).pontuaCorrida) continue;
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
    );
    return ts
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
        .toList();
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
  late String _moldura;
  late final String _conta;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _nome = TextEditingController(text: widget.dados['nome'] as String);
    _avatar = widget.dados['avatar'] as String;
    _moldura = widget.dados['molduraEquipada'] as String;
    _conta = ServicoArmazenamento.contaAtual;
  }

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _molduras() async {
    if (_busy) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            TelaMolduras(somenteInventario: true, avatarPreview: _avatar),
      ),
    );
    if (!mounted || ServicoArmazenamento.contaAtual != _conta) return;
    final dados = await ServicoArmazenamento.carregarDados();
    if (mounted && ServicoArmazenamento.contaAtual == _conta) {
      setState(() => _moldura = dados['molduraEquipada'] as String);
    }
  }

  Future<void> _photo() async {
    setState(() => _busy = true);
    try {
      if (ServicoArmazenamento.contaAtual != _conta) {
        throw StateError('Sua conta mudou.');
      }
      if (!await aceitarTermosComunidade(context, _conta) ||
          !mounted ||
          ServicoArmazenamento.contaAtual != _conta) {
        return;
      }
      final path = await ServicoSocial.instance.escolherFoto(
        'avatar',
        ajustar: (bytes) async {
          if (!mounted) return null;
          return Navigator.of(context).push<Uint8List>(
            MaterialPageRoute(builder: (_) => TelaRecortarAvatar(bytes: bytes)),
          );
        },
      );
      if (mounted &&
          path != null &&
          ServicoArmazenamento.contaAtual == _conta) {
        setState(() => _avatar = 'photo:$path');
      }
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
      if (ServicoArmazenamento.contaAtual != _conta) {
        throw StateError('Sua conta mudou.');
      }
      final d = await ServicoArmazenamento.carregarDados();
      if (ServicoArmazenamento.contaAtual != _conta) {
        throw StateError('Sua conta mudou.');
      }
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
    appBar: AppBar(title: const TextoStrider('Sua identidade')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: StriderAvatar(
            avatar: _avatar,
            prestigio: (widget.dados['prestigio'] as num?)?.toInt() ?? 0,
            frameId: _moldura,
            radius: 56,
            frame: StriderUI.corMoldura(_moldura),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _busy ? null : _photo,
          icon: const Icon(Icons.photo_library_outlined),
          label: const TextoStrider('ALTERAR PARA FOTO REAL'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.filter_frames_outlined),
          title: const TextoStrider('Moldura do perfil'),
          subtitle: Text(EstiloMoldura.obter(_moldura).nome),
          trailing: const Icon(Icons.chevron_right),
          onTap: _busy ? null : _molduras,
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _nome,
          maxLength: 80,
          decoration: const InputDecoration(labelText: 'Seu nome'),
        ),
        const SizedBox(height: 20),
        const TextoStrider(
          'OU ESCOLHA UM AVATAR',
          style: TextStyle(
            fontFamily: StriderUI.font,
            fontFeatures: [FontFeature.tabularFigures()],
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            for (final emoji in [
              '🏃',
              '🏃‍♀️',
              '⚡',
              '🔥',
              '🦁',
              '🦅',
              '👑',
              '🚀',
            ])
              Semantics(
                button: true,
                selected: _avatar == emoji,
                child: ToqueStrider(
                  onTap: _busy ? null : () => setState(() => _avatar = emoji),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _avatar == emoji
                                ? verdeStrider
                                : Colors.transparent,
                          ),
                        ),
                        child: StriderAvatar(avatar: emoji, radius: 22),
                      ),
                      if (_avatar == emoji)
                        const Positioned(
                          right: -1,
                          bottom: 0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: verdeStrider,
                              shape: BoxShape.circle,
                            ),
                            child: Padding(
                              padding: EdgeInsets.all(2),
                              child: Icon(
                                Icons.check_rounded,
                                color: Colors.black,
                                size: 12,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 30),
        const TextoStrider(
          'Ajuste o corte e o zoom da foto. Sua moldura continua equipada.',
          style: TextStyle(color: Colors.white38, fontSize: 12),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _save,
          style: FilledButton.styleFrom(
            backgroundColor: verdeStrider,
            foregroundColor: Colors.black,
          ),
          child: TextoStrider(_busy ? 'SALVANDO…' : 'SALVAR PERFIL'),
        ),
      ],
    ),
  );
}
