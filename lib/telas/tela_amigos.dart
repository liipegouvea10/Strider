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
    final p = perfil;
    if (busy || p == null) return;
    final seguir = p['following'] != true;
    setState(() => busy = true);
    try {
      if (!seguir &&
          !await confirmarDeixarDeSeguir(
            context,
            nome: p['name'],
            avatar: p['avatar'],
            moldura: p['frame'],
          )) {
        return;
      }
      if (!mounted) return;
      await widget.service.seguir(widget.id, seguir);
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
            const SizedBox(height: 14),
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

enum _AcaoDaRede { desafiar, convidarClan }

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
        final seguir = p['following'] != true;
        if (!seguir &&
            !await confirmarDeixarDeSeguir(
              context,
              nome: p['name'],
              avatar: p['avatar'],
              moldura: p['frame'],
            )) {
          return;
        }
        if (!mounted) return;
        await service.seguir(id, seguir);
        await load();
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
          for (final (indice, p) in pessoas.indexed) ...[
            if (seletor || widget.selecionarCorredor)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ContornosDestacados(
                  child: PremiumCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    accent: const Color(0xFF585858),
                    child: _linhaCorredor(p, selecao: true),
                  ),
                ),
              )
            else ...[
              _linhaCorredor(p, selecao: false),
              if (indice < pessoas.length - 1)
                const Divider(height: 1, indent: 54, color: StriderUI.divider),
            ],
          ],
          if (next != null)
            TextButton(
              onPressed: loading ? null : () => load(mais: true),
              child: const TextoStrider('Carregar mais'),
            ),
        ],
      ),
    ),
  );

  Widget _linhaCorredor(Map<String, dynamic> p, {required bool selecao}) {
    final id = p['id'] as String;
    final nome = p['name'] as String;
    final acoes = id == service.owner
        ? null
        : selecao
        ? _botaoConvite(p, id)
        : _acoesDaRede(p, id, nome);

    return LayoutBuilder(
      key: ValueKey(id),
      builder: (context, constraints) {
        final escala = MediaQuery.textScalerOf(context).scale(12);
        final acoesAbaixo =
            acoes != null &&
            (selecao
                ? constraints.maxWidth < 278 || escala > 16
                : constraints.maxWidth < 128 + escala * 8.5);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              horizontalTitleGap: 12,
              minLeadingWidth: 40,
              titleAlignment: ListTileTitleAlignment.center,
              leading: StriderAvatar(
                avatar: p['avatar'],
                frameId: p['frame'],
                prestigio: p['prestige'] ?? 0,
                radius: 20,
              ),
              title: Text(
                nome,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: selecao ? null : FontWeight.w600),
              ),
              trailing: acoesAbaixo ? null : acoes,
              onTap: () async {
                if (widget.selecionarCorredor) {
                  await acao(p);
                  return;
                }
                await Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PerfilCorredor(id: id, service: service),
                  ),
                );
                if (mounted) load();
              },
            ),
            if (acoesAbaixo) acoes,
          ],
        );
      },
    );
  }

  Widget _botaoConvite(Map<String, dynamic> p, String id) => OutlinedButton(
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

  Widget _acoesDaRede(Map<String, dynamic> p, String id, String nome) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      BotaoSeguir(
        discreto: true,
        following: p['following'] == true,
        onTap: ocupados.contains(id) ? null : () => acao(p),
      ),
      PopupMenuButton<_AcaoDaRede>(
        tooltip: mensagemStrider(context, 'Ações de {name}', {'name': nome}),
        icon: const Icon(Icons.more_horiz, color: StriderUI.secondary),
        onSelected: (acao) async {
          if (acao == _AcaoDaRede.convidarClan) {
            await convidarParaClan(
              context,
              id: id,
              nome: nome,
              service: service,
            );
          } else {
            await desafiarCorredor(
              context,
              id: id,
              nome: nome,
              service: service,
            );
          }
        },
        itemBuilder: (_) => [
          const PopupMenuItem(
            value: _AcaoDaRede.desafiar,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.bolt_outlined),
              title: TextoStrider('Desafiar para Duelo'),
            ),
          ),
          if (_canInviteClan)
            const PopupMenuItem(
              value: _AcaoDaRede.convidarClan,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.shield_outlined),
                title: TextoStrider('Convidar para Clã'),
              ),
            ),
        ],
      ),
    ],
  );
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
