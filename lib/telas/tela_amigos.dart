import 'package:strider/l10n/texto_strider.dart';
import '../ui/emblema_progressao.dart';
import '../ui/atalhos_perfil.dart';
import '../social/menu_moderacao.dart';
import '../ui/acoes_perfil_corredor.dart';
import '../social/grupos_perfil.dart';
import '../ui/lotacao_clan.dart';
import '../ui/botao_seguir.dart';
import '../ui/avatar_ampliado.dart';
import 'conteudo_perfil_publico.dart';
import '../social/desafiar_corredor.dart';
import '../ui/feedback_strider.dart';
import 'detalhes_corrida.dart';
import 'historico_duelos.dart';
import '../ui/card_corrida.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../convites_strider.dart';
import '../servico_feed.dart';
import '../servico_social.dart';
import '../ui/strider_ui.dart';
import 'tela_contatos.dart';

class ContadoresRede extends StatelessWidget {
  const ContadoresRede({
    super.key,
    required this.perfil,
    required this.onAbrir,
  });
  final Map<String, dynamic> perfil;
  final ValueChanged<String> onAbrir;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final item in [
        ('followers', 'Seguidores', perfil['followers']),
        ('following', 'Seguindo', perfil['following_count']),
      ])
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: ToqueStrider(
                onTap: () => onAbrir(item.$1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 10,
                  ),
                  child: Builder(
                    builder: (context) {
                      final quantidade = '${item.$3 ?? '—'}';
                      final numero = FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          quantidade,
                          style: const TextStyle(
                            fontFamily: StriderUI.font,
                            fontFeatures: [FontFeature.tabularFigures()],
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            color: Colors.white,
                          ),
                        ),
                      );
                      final rotulo = FittedBox(
                        fit: BoxFit.scaleDown,
                        child: TextoStrider(
                          item.$2,
                          style: const TextStyle(fontSize: 11),
                        ),
                      );
                      if (quantidade.length >= 6 ||
                          MediaQuery.textScalerOf(context).scale(18) > 23.4) {
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [numero, const SizedBox(height: 3), rotulo],
                        );
                      }
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: numero),
                          const SizedBox(width: 4),
                          Flexible(child: rotulo),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class PerfilCorredor extends StatefulWidget {
  const PerfilCorredor({super.key, required this.id, required this.service});
  final String id;
  final ServicoFeed service;
  @override
  State<PerfilCorredor> createState() => _PerfilCorredorState();
}

class _PerfilCorredorState extends State<PerfilCorredor> {
  Map<String, dynamic>? perfil;
  String? erro;
  bool busy = false;
  late final StreamSubscription<void> sub;
  String abaPublica = 'Progresso';
  int versao = 0;
  @override
  void initState() {
    super.initState();
    sub = widget.service.observarRede().listen((_) => load());
    load();
  }

  @override
  void dispose() {
    sub.cancel();
    super.dispose();
  }

  Future<void> load() async {
    final n = ++versao;
    try {
      final p = await widget.service.pagina('strider_social_profile', {
        'p_id': widget.id,
      });
      if (mounted && n == versao) {
        setState(() {
          perfil = p;
          erro = null;
        });
      }
    } catch (e) {
      if (mounted && n == versao) setState(() => erro = ServicoSocial.erro(e));
    }
  }

  Future<void> toggle() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.service.seguir(widget.id, perfil!['following'] != true);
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

  @override
  Widget build(BuildContext context) {
    final p = perfil;
    return Scaffold(
      appBar: AppBar(
        title: const TextoStrider('Perfil do corredor'),
        actions: [
          if (p != null &&
              widget.service.owner != null &&
              widget.id != widget.service.owner)
            MenuModeracao(
              service: widget.service,
              tipo: 'runner',
              id: widget.id,
              autor: widget.id,
              rotulo: 'corredor',
              aoBloquear: () => Navigator.maybePop(context),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (erro != null)
            TextButton(
              onPressed: load,
              child: Text('$erro · Tentar novamente'),
            ),
          if (p == null && erro == null) const LinearProgressIndicator(),
          if (p != null) ...[
            Center(
              child: GestureDetector(
                onTap: () => ampliarAvatar(
                  context,
                  avatar: p['avatar'] ?? '🏃',
                  frame: p['frame'],
                  prestige: (p['prestige'] as num?)?.toInt() ?? 0,
                  seloPrestigio3D: true,
                ),
                child: StriderAvatar(
                  avatar: p['avatar'],
                  frameId: p['frame'],
                  prestigio: p['prestige'] ?? 0,
                  seloPrestigio3D: true,
                  radius: 44,
                ),
              ),
            ),
            Text(
              p['name'],
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            TextoPrestigioPerfil(nivel: (p['prestige'] as num?)?.toInt() ?? 0),
            ContadoresRede(
              perfil: p,
              onAbrir: (scope) => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => TelaAmigos(
                    service: widget.service,
                    perfil: widget.id,
                    escopo: scope,
                  ),
                ),
              ),
            ),
            if (widget.id != widget.service.owner)
              AcoesPerfilCorredor(
                following: p['following'] == true,
                onSeguir: busy ? null : toggle,
                onDesafiar: () => desafiarCorredor(
                  context,
                  id: widget.id,
                  nome: p['name'],
                  service: widget.service,
                ),
              ),
            const SizedBox(height: 16),
            ResumoHistoricoDuelos(user: widget.id, service: widget.service),
            const SizedBox(height: 16),
            if (widget.id != widget.service.owner)
              ConviteClanPerfil(
                key: ValueKey('convite-clan-${widget.id}'),
                id: widget.id,
                nome: p['name'],
                service: widget.service,
              ),
            AtalhosPerfil(
              key: ValueKey('atalhos-${widget.id}'),
              user: widget.id,
              nome: p['name'] as String?,
              service: widget.service,
            ),
            const SizedBox(height: 16),
            AbasPerfil3D(
              selecionada: abaPublica,
              onSelecionar: (v) => setState(() => abaPublica = v),
            ),
            const SizedBox(height: 16),
            if (abaPublica == 'Progresso')
              ProgressoPublico(
                id: widget.id,
                service: widget.service,
                nome: p['name'] as String?,
              )
            else if (abaPublica == 'Atividades')
              HistoricoPublico(service: widget.service, id: widget.id, autor: p)
            else
              GaleriaPublica(id: widget.id, service: widget.service),
          ],
        ],
      ),
    );
  }
}

class TelaAmigos extends StatefulWidget {
  const TelaAmigos({
    super.key,
    this.service,
    this.perfil,
    this.escopo = 'discover',
    this.tipoConvite,
    this.alvoConvite,
    this.selecionarCorredor = false,
  });
  final ServicoFeed? service;
  final String? perfil, tipoConvite, alvoConvite;
  final String escopo;
  final bool selecionarCorredor;
  @override
  State<TelaAmigos> createState() => _TelaAmigosState();
}

class _TelaAmigosState extends State<TelaAmigos> {
  late final service = widget.service ?? ServicoFeed();
  late String scope = widget.escopo;
  final busca = TextEditingController();
  List<Map<String, dynamic>> pessoas = [], convites = [];
  final ocupados = <String>{}, enviados = <String>{};
  int? next;
  bool loading = false;
  String? erro;
  Timer? timer;
  late final StreamSubscription<void> sub;
  StreamSubscription<void>? _clanSub;
  int versao = 0;
  Map<String, dynamic> _clanCapacity = {};
  Set<String> _membrosClan = {};
  bool _canInviteClan = false;
  bool get _conviteClan => widget.tipoConvite == 'clan';
  bool get _podeConvidarClan =>
      !_conviteClan || LotacaoClan.fromMap(_clanCapacity).podeEntrar;
  bool get seletor => widget.tipoConvite != null;
  @override
  void initState() {
    super.initState();
    sub = service.observarRede().listen((_) {
      agendar();
    });
    if (_conviteClan && widget.alvoConvite != null) {
      _clanSub = service
          .observarClan(widget.alvoConvite!)
          .listen((_) => agendar());
    }
    load();
  }

  void agendar() {
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 250), () {
      if (mounted) load();
    });
  }

  @override
  void dispose() {
    sub.cancel();
    _clanSub?.cancel();
    timer?.cancel();
    busca.dispose();
    super.dispose();
  }

  Future<void> load({bool mais = false}) async {
    final n = ++versao;
    if (!mounted) return;
    setState(() {
      loading = true;
      erro = null;
    });
    try {
      if (_conviteClan) {
        final capacity = await service.pagina('strider_clan_capacity', {
          'p_clan': widget.alvoConvite,
        });
        if (!mounted || versao != n) return;
        final invitations = await service.pagina('strider_clan_invite_state', {
          'p_clan': widget.alvoConvite,
        });
        if (!mounted || versao != n) return;
        setState(() {
          _clanCapacity = capacity;
          enviados
            ..clear()
            ..addAll(
              (invitations['items'] as List? ?? [])
                  .where((v) => v['status'] == 'pending')
                  .map((v) => v['id'] as String),
            );
          _membrosClan = Set<String>.from(
            invitations['members'] as List? ?? [],
          );
        });
      } else if (!seletor && !widget.selecionarCorredor) {
        Map<String, dynamic> clans = {};
        try {
          clans = await service.pagina('strider_managed_clans');
        } catch (_) {
          /* Existing runner search remains available. */
        }
        if (!mounted || versao != n) return;
        setState(
          () => _canInviteClan = (clans['items'] as List? ?? []).isNotEmpty,
        );
      }
      final resultado = mais ? [...pessoas] : <Map<String, dynamic>>[];
      int? offset = mais ? next : 0;
      do {
        final pagina = await service.pagina('strider_network', {
          'p_id': widget.perfil ?? service.owner,
          'p_scope': scope,
          'p_query': busca.text.trim(),
          'p_offset': offset,
        });
        if (!mounted || versao != n) return;
        resultado.addAll(itensFeed(pagina));
        offset = pagina['next_offset'] as int?;
      } while (!mais && offset != null && resultado.length < pessoas.length);
      final inbox = scope == 'discover' && !seletor
          ? await service.convitesRecebidos()
          : <Map<String, dynamic>>[];
      if (mounted && n == versao) {
        setState(() {
          pessoas = resultado;
          next = offset;
          convites = inbox;
        });
      }
    } catch (e) {
      if (mounted && n == versao) setState(() => erro = ServicoSocial.erro(e));
    } finally {
      if (mounted && n == versao) setState(() => loading = false);
    }
  }

  Future<void> acao(Map<String, dynamic> p) async {
    if (widget.selecionarCorredor) {
      Navigator.pop(context, p);
      return;
    }
    final id = p['id'] as String;
    if (ocupados.contains(id) ||
        !_podeConvidarClan ||
        _conviteClan && (enviados.contains(id) || _membrosClan.contains(id))) {
      return;
    }
    setState(() => ocupados.add(id));
    try {
      if (seletor) {
        if (_conviteClan) {
          final capacity = await service.pagina('strider_clan_capacity', {
            'p_clan': widget.alvoConvite,
          });
          if (!mounted) return;
          setState(() => _clanCapacity = capacity);
          if (!LotacaoClan.fromMap(capacity).podeEntrar) return;
        }
        await service.chamar('strider_invite_connection', {
          'p_recipient': id,
          'p_kind': widget.tipoConvite,
          'p_target': widget.alvoConvite,
        });
        if (mounted) setState(() => enviados.add(id));
      } else {
        await service.seguir(id, p['following'] != true);
        if (mounted) await load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
      if (_conviteClan && mounted) await load();
    } finally {
      if (mounted) setState(() => ocupados.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: TextoStrider(
        widget.selecionarCorredor
            ? 'Selecionar corredor'
            : seletor
            ? 'Convidar conexão'
            : 'Rede de corredores',
      ),
      actions: [
        if (!seletor && !widget.selecionarCorredor && widget.perfil == null)
          IconButton(
            tooltip: mensagemStrider(context, 'Encontrar contatos'),
            icon: const Icon(Icons.contacts_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => TelaContatos(service: service),
              ),
            ),
          ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: () => load(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 6,
            children: [
              for (final tab in {
                if (!seletor &&
                    !widget.selecionarCorredor &&
                    widget.perfil == null)
                  'discover': 'Descobrir',
                'followers': 'Seguidores',
                'following': 'Seguindo',
              }.entries)
                ChoiceChip(
                  label: TextoStrider(tab.value),
                  selected: scope == tab.key,
                  onSelected: (_) {
                    setState(() {
                      scope = tab.key;
                      pessoas = [];
                      next = null;
                      convites = [];
                    });
                    load();
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: busca,
            maxLength: 80,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: mensagemStrider(context, 'Buscar corredor'),
              counterText: '',
            ),
            onChanged: (_) => agendar(),
          ),
          const SizedBox(height: 14),
          if (_conviteClan) ...[
            LotacaoClanTexto(clan: _clanCapacity, compacto: true),
            if (LotacaoClan.fromMap(_clanCapacity).cheio)
              const AvisoClanLotado(),
          ],
          for (final c in convites)
            ListTile(
              leading: const Icon(Icons.mail_outline),
              title: TextoStrider(
                c['kind'] == 'duel' ? 'Convite para duelo' : 'Convite para clã',
              ),
              subtitle: Text(c['name'] ?? ''),
              onTap: () async {
                try {
                  await service.dispensarConvite(c);
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  ConvitesStrider.receber(
                    Uri.parse("strider://${c['kind']}/${c['target']}"),
                  );
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(ServicoSocial.erro(e))),
                    );
                  }
                }
              },
            ),
          if (loading) const LinearProgressIndicator(),
          if (erro != null)
            TextButton(
              onPressed: () => load(),
              child: Text('$erro · Tentar novamente'),
            ),
          if (!loading && erro == null && pessoas.isEmpty)
            const ListTile(title: TextoStrider('Nenhum corredor encontrado.')),
          for (final p in pessoas)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ContornosDestacados(
                child: PremiumCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  accent: const Color(0xFF585858),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final acoes = p['id'] == service.owner
                          ? null
                          : _acoesCorredor(p);
                      final cabeNaLinha =
                          constraints.maxWidth >= 278 &&
                          MediaQuery.textScalerOf(context).scale(12) <= 16;
                      return Column(
                        children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            horizontalTitleGap: 10,
                            minLeadingWidth: 40,
                            titleAlignment: ListTileTitleAlignment.center,
                            leading: StriderAvatar(
                              avatar: p['avatar'],
                              frameId: p['frame'],
                              prestigio: p['prestige'] ?? 0,
                              radius: 20,
                            ),
                            title: Text(
                              p['name'],
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () async {
                              if (widget.selecionarCorredor) {
                                await acao(p);
                                return;
                              }
                              await Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => PerfilCorredor(
                                    id: p['id'],
                                    service: service,
                                  ),
                                ),
                              );
                              if (mounted) load();
                            },
                            trailing: cabeNaLinha ? acoes : null,
                          ),
                          if (!cabeNaLinha && acoes != null)
                            Align(
                              alignment: Alignment.centerRight,
                              child: acoes,
                            ),
                          if (_canInviteClan &&
                              !seletor &&
                              !widget.selecionarCorredor &&
                              p['id'] != service.owner)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => convidarParaClan(
                                  context,
                                  id: p['id'],
                                  nome: p['name'],
                                  service: service,
                                ),
                                icon: const Icon(
                                  Icons.shield_outlined,
                                  size: 17,
                                ),
                                label: const TextoStrider('Convidar para Clã'),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          if (next != null)
            TextButton(
              onPressed: loading ? null : () => load(mais: true),
              child: const TextoStrider('Carregar mais'),
            ),
        ],
      ),
    ),
  );

  Widget _acoesCorredor(Map<String, dynamic> p) {
    final id = p['id'] as String;
    if (seletor || widget.selecionarCorredor) {
      return OutlinedButton(
        onPressed:
            _membrosClan.contains(id) ||
                !_podeConvidarClan ||
                ocupados.contains(id) ||
                enviados.contains(id)
            ? null
            : () => acao(p),
        child: TextoStrider(
          _conviteClan && _membrosClan.contains(id)
              ? 'Já integrante'
              : enviados.contains(id)
              ? (_conviteClan ? '✓ Convite Enviado' : 'Enviado')
              : 'Convidar',
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: mensagemStrider(context, 'Desafiar {name}', {
            'name': p['name'],
          }),
          icon: const Icon(Icons.bolt, color: StriderUI.emphasis, size: 20),
          onPressed: () => desafiarCorredor(
            context,
            id: id,
            nome: p['name'],
            service: service,
          ),
        ),
        const SizedBox(width: 4),
        SizedBox(
          width: (MediaQuery.textScalerOf(context).scale(12) * 5.6 + 35).clamp(
            102.0,
            160.0,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: BotaoSeguir(
              discreto: true,
              following: p['following'] == true,
              onTap: ocupados.contains(id) ? null : () => acao(p),
            ),
          ),
        ),
      ],
    );
  }
}

class HistoricoPublico extends StatefulWidget {
  const HistoricoPublico({
    super.key,
    required this.service,
    required this.id,
    this.autor = const {},
  });
  final Map<String, dynamic> autor;
  final ServicoFeed service;
  final String id;
  @override
  State<HistoricoPublico> createState() => _HistoricoPublicoState();
}

class _HistoricoPublicoState extends State<HistoricoPublico> {
  final atividades = <Map<String, dynamic>>[];
  int total = 0;
  num km = 0, seg = 0;
  bool busy = false;
  String? erro;
  @override
  void initState() {
    super.initState();
    carregar();
  }

  Future<void> carregar() async {
    if (busy) return;
    setState(() {
      busy = true;
      erro = null;
    });
    try {
      final r = await widget.service.pagina('strider_public_runs', {
        'p_user': widget.id,
        'p_offset': atividades.length,
      });
      if (mounted) {
        setState(() {
          atividades.addAll(itensFeed(r));
          total = r['count'];
          km = r['km'];
          seg = r['seconds'];
        });
      }
    } catch (e) {
      if (mounted) setState(() => erro = ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 24),
      TextoStrider(
        'Atividades públicas',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      if (erro == null)
        Text(
          '$total atividades • ${km.toStringAsFixed(1)} km • ${tempoFeed(seg)}',
        ),
      for (final r in atividades)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: ToqueStrider(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => DetalhesCorrida(r)),
            ),
            child: CardCorrida(
              post: {
                ...r,
                'name': widget.autor['name'] ?? 'Corredor',
                'avatar': widget.autor['avatar'] ?? '🏃',
                'frame': widget.autor['frame'],
                'prestige': widget.autor['prestige'] ?? 0,
                'route': r['route'] ?? [],
                'likes': 0,
                'comments': 0,
              },
              somenteLeitura: true,
              onCurtir: (_) async => {},
              onComentarios: () {},
            ),
          ),
        ),
      if (busy) const LinearProgressIndicator(),
      if (erro != null || atividades.length < total)
        TextButton(
          onPressed: busy ? null : carregar,
          child: Text(erro ?? 'Carregar mais'),
        ),
    ],
  );
}
