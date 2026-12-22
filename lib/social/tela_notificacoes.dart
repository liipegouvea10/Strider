import 'package:strider/l10n/texto_strider.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../servico_social.dart';
import '../telas/tela_amigos.dart';
import '../telas/detalhes_corrida.dart';
import '../telas/telas_social.dart';
import '../ui/strider_ui.dart';
import '../ui/feedback_strider.dart';
import 'servico_notificacoes.dart';
import 'servico_push.dart';
import '../convites_strider.dart';

class SinoNotificacoes extends StatefulWidget {
  const SinoNotificacoes({super.key});
  @override
  State<SinoNotificacoes> createState() => _SinoNotificacoesState();
}

class _SinoNotificacoesState extends State<SinoNotificacoes>
    with WidgetsBindingObserver {
  late final service = ServicoNotificacoes();
  StreamSubscription<void>? sub;
  int unread = 0;
  int versao = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    sub = service.observar().listen((_) => load());
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    sub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) load();
  }

  Future<void> load() async {
    final v = ++versao;
    try {
      final data = await service.listar();
      if (mounted && versao == v) {
        setState(() => unread = (data['unread'] as num? ?? 0).toInt());
      }
    } catch (_) {
      /* Mantém a navegação disponível offline. */
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: unread > 0 ? 'Notificações: $unread não lidas' : 'Notificações',
    icon: Badge(
      isLabelVisible: unread > 0,
      backgroundColor: StriderUI.primary,
      child: const Icon(
        Icons.notifications_outlined,
        color: StriderUI.activeText,
      ),
    ),
    onPressed: () async {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => TelaNotificacoes(service: service),
        ),
      );
      await load();
    },
  );
}

class TelaNotificacoes extends StatefulWidget {
  const TelaNotificacoes({super.key, this.service});
  final ServicoNotificacoes? service;
  @override
  State<TelaNotificacoes> createState() => _TelaNotificacoesState();
}

class _TelaNotificacoesState extends State<TelaNotificacoes> {
  late final service = widget.service ?? ServicoNotificacoes();
  StreamSubscription<void>? sub;
  List<Map<String, dynamic>> items = [];
  String filter = 'all';
  String? erro;
  int? next;
  int versao = 0;
  bool busy = false;
  final ocupados = <String>{};
  @override
  void initState() {
    super.initState();
    sub = service.observar().listen((_) => load());
    load();
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  Future<void> load({bool mais = false}) async {
    if (mais && busy) return;
    final v = ++versao;
    setState(() {
      busy = true;
      erro = null;
    });
    try {
      final data = await service.listar(
        filtro: filter,
        offset: mais ? next ?? 0 : 0,
      );
      if (mounted && v == versao) {
        setState(() {
          final novos = List<Map<String, dynamic>>.from(
            data['items'] as List? ?? [],
          );
          items = {
            for (final n in [
              ...(mais ? items : <Map<String, dynamic>>[]),
              ...novos,
            ])
              n['id']: n,
          }.values.toList();
          next = data['next_offset'] as int?;
        });
      }
    } catch (e) {
      if (mounted && v == versao) setState(() => erro = ServicoSocial.erro(e));
    } finally {
      if (mounted && v == versao) setState(() => busy = false);
    }
  }

  Future<void> acao(Map<String, dynamic> n, {bool? aceitar}) async {
    final id = n['id'] as String;
    if (ocupados.contains(id)) return;
    setState(() => ocupados.add(id));
    try {
      if (aceitar != null) {
        await service.rede.chamar(
          aceitar ? 'strider_accept_duel' : 'strider_decline_duel',
          {'p_duel': n['duel_id']},
        );
      }
      await service.ler(id: id);
      if (!mounted) return;
      if (aceitar != false) {
        if ((n['kind'] == 'training_due' || n['kind'] == 'training_missed') &&
            n['event_key'] is String) {
          Navigator.pop(context);
          ConvitesStrider.receber(
            Uri(
              scheme: 'strider',
              host: 'training',
              path: '/${n['event_key']}',
            ),
          );
          return;
        }
        if (n['duel_id'] != null) {
          await Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => TelaDuelo(id: n['duel_id']),
            ),
          );
        } else if (n['post_id'] != null) {
          final run = await service.rede.pagina('strider_public_activity', {
            'p_post': n['post_id'],
          });
          if (!mounted) return;
          await Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => DetalhesCorrida(run)),
          );
        } else if (n['actor'] != null) {
          await Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  PerfilCorredor(id: n['actor'], service: service.rede),
            ),
          );
        }
      }
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
      await load();
    } finally {
      if (mounted) setState(() => ocupados.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const TextoStrider('Notificações e Atividades'),
      actions: [
        IconButton(
          tooltip: 'Marcar todas como lidas',
          onPressed: busy
              ? null
              : () async {
                  try {
                    await service.ler();
                    await load();
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(ServicoSocial.erro(e))),
                      );
                    }
                  }
                },
          icon: const Icon(Icons.done_all, color: StriderUI.activeText),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in {
                  'all': 'Todas',
                  'invites': 'Convites de Duelo',
                  'social': 'Social',
                }.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f.value),
                      side: BorderSide.none,
                      selected: filter == f.key,
                      onSelected: (_) {
                        setState(() {
                          filter = f.key;
                          items = [];
                        });
                        load();
                      },
                    ),
                  ),
              ],
            ),
          ),
          if (ServicoPush.configurado) const PreferenciaNotificacoes(),
          const SizedBox(height: 12),
          if (erro != null)
            TextButton(
              onPressed: load,
              child: Text('$erro · Tentar novamente'),
            ),
          if (!busy && erro == null && items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: TextoStrider('Nenhuma notificação por enquanto.'),
            ),
          for (final n in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ToqueStrider(
                onTap: ocupados.contains(n['id']) ? null : () => acao(n),
                child: PremiumCard(
                  borderColor: Colors.transparent,
                  gradientColors: n['read_at'] == null
                      ? const [Color(0xFF18241E), StriderUI.surface]
                      : null,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StriderAvatar(
                            avatar: n['avatar'] as String? ?? '🏃',
                            frameId: n['frame'],
                            radius: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(mensagemNotificacao(n)),
                                const SizedBox(height: 6),
                                Text(
                                  tempoNotificacao(n['created_at']),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.white54,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            switch (n['kind']) {
                              'follow' => Icons.person_add_alt_1,
                              'run' => Icons.directions_run,
                              'contact_joined' => Icons.contacts_outlined,
                              'training_due' || 'training_missed' =>
                                Icons.calendar_month_outlined,
                              _ => Icons.bolt,
                            },
                            color: StriderUI.activeText,
                            size: 20,
                          ),
                        ],
                      ),
                      if (n['kind'] == 'duel_invite' &&
                          n['duel_status'] == 'open' &&
                          (n['invitation_status'] == 'pending' ||
                              n['invitation_status'] == null)) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          children: [
                            FilledButton(
                              onPressed: ocupados.contains(n['id'])
                                  ? null
                                  : () => acao(n, aceitar: true),
                              child: const TextoStrider('Aceitar'),
                            ),
                            TextButton(
                              onPressed: ocupados.contains(n['id'])
                                  ? null
                                  : () => acao(n, aceitar: false),
                              child: const TextoStrider('Recusar'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          if (busy) const LinearProgressIndicator(),
          if (next != null)
            TextButton(
              onPressed: busy ? null : () => load(mais: true),
              child: const TextoStrider('Carregar mais'),
            ),
        ],
      ),
    ),
  );
}

class PreferenciaNotificacoes extends StatefulWidget {
  const PreferenciaNotificacoes({
    super.key,
    this.contentPadding = const EdgeInsets.symmetric(horizontal: 6),
  });

  final EdgeInsetsGeometry contentPadding;

  @override
  State<PreferenciaNotificacoes> createState() =>
      _PreferenciaNotificacoesState();
}

class _PreferenciaNotificacoesState extends State<PreferenciaNotificacoes> {
  late final AppLifecycleListener _ciclo;
  var _estado = EstadoNotificacoes.desativadas;
  bool get _ativo => _estado == EstadoNotificacoes.ativas;
  bool _ocupado = true;
  bool? _rotaAtual;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(
      onResume: () {
        if (!_ocupado) unawaited(_sincronizar());
      },
    );
    unawaited(_sincronizar());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final atual = ModalRoute.isCurrentOf(context) ?? true;
    final voltou = atual && _rotaAtual == false;
    _rotaAtual = atual;
    if (voltou && !_ocupado) unawaited(_sincronizar());
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  Future<void> _sincronizar() async {
    setState(() => _ocupado = true);
    final estado = await ServicoPush.estadoNesteDispositivo();
    if (!mounted) return;
    setState(() {
      _estado = estado;
      _ocupado = false;
    });
  }

  Future<void> _alterar(bool ligar) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final resultado = ligar
        ? await ServicoPush.ativar()
        : await ServicoPush.desativarNesteDispositivo();
    final estado = switch (resultado) {
      ResultadoPush.sucesso =>
        ligar ? EstadoNotificacoes.ativas : EstadoNotificacoes.desativadas,
      ResultadoPush.permissaoNegada => EstadoNotificacoes.bloqueadas,
      ResultadoPush.falha => await ServicoPush.estadoNesteDispositivo(),
    };
    if (!mounted) return;
    setState(() {
      _estado =
          ligar &&
              resultado == ResultadoPush.falha &&
              estado == EstadoNotificacoes.desativadas
          ? EstadoNotificacoes.falha
          : estado;
      _ocupado = false;
    });
    final mensagem = switch (resultado) {
      ResultadoPush.sucesso =>
        ligar
            ? 'Notificações ativadas com sucesso!'
            : 'Notificações desativadas.',
      ResultadoPush.permissaoNegada =>
        'As notificações estão bloqueadas. Você pode liberá-las nos ajustes do Strider.',
      ResultadoPush.falha =>
        ligar
            ? 'Não foi possível ativar as notificações. Tente novamente.'
            : 'Não foi possível confirmar a desativação. Verifique a conexão.',
    };
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: TextoStrider(mensagem),
          action: resultado == ResultadoPush.permissaoNegada
              ? SnackBarAction(
                  label: mensagemStrider(context, 'Abrir Configurações'),
                  onPressed: _abrirConfiguracoes,
                )
              : null,
        ),
      );
  }

  Future<void> _abrirConfiguracoes() async {
    try {
      await ServicoPush.abrirConfiguracoes();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextoStrider('Abra os ajustes do Strider no aparelho.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final estado = ServicoPush.configurado
        ? _estado
        : EstadoNotificacoes.semConfiguracao;
    final bloqueadas = estado == EstadoNotificacoes.bloqueadas;
    final falha = estado == EstadoNotificacoes.falha;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: widget.contentPadding,
          secondary: const Icon(
            Icons.notifications_active_outlined,
            size: 23,
            color: StriderUI.activeText,
          ),
          title: const TextoStrider('Receber notificações no celular'),
          subtitle: TextoStrider(
            switch (estado) {
              EstadoNotificacoes.semConfiguracao =>
                'Notificações indisponíveis nesta versão do app.',
              EstadoNotificacoes.bloqueadas =>
                'Notificações bloqueadas nos ajustes do celular.',
              EstadoNotificacoes.falha =>
                'Não foi possível conectar as notificações.',
              EstadoNotificacoes.ativas =>
                'Notificações ativadas neste dispositivo',
              EstadoNotificacoes.desativadas => 'Notificações desativadas',
            },
            style: TextStyle(
              color: _ativo ? StriderUI.activeText : Colors.white60,
            ),
          ),
          value: _ativo,
          onChanged:
              _ocupado ||
                  bloqueadas ||
                  estado == EstadoNotificacoes.semConfiguracao
              ? null
              : _alterar,
        ),
        if (bloqueadas || falha)
          Padding(
            padding: widget.contentPadding,
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _ocupado
                    ? null
                    : bloqueadas
                    ? _abrirConfiguracoes
                    : () => _alterar(true),
                child: TextoStrider(
                  bloqueadas ? 'Abrir ajustes' : 'Tentar novamente',
                ),
              ),
            ),
          ),
      ],
    );
  }
}
