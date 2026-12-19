import 'package:strider/l10n/texto_strider.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../servico_feed.dart';
import '../servico_social.dart';
import '../ui/strider_ui.dart';
import '../ui/atalho_perfil_quadrado.dart';
import '../ui/lotacao_clan.dart';
import '../ui/molduras_clan.dart';
import '../telas/telas_social.dart';

class GruposPerfil extends StatefulWidget {
  const GruposPerfil({
    super.key,
    required this.user,
    this.service,
    this.compacto = false,
    this.visualPerfil = false,
  });
  final String user;
  final ServicoFeed? service;
  final bool compacto;
  final bool visualPerfil;
  @override
  State<GruposPerfil> createState() => _GruposPerfilState();
}

class _GruposPerfilState extends State<GruposPerfil> {
  late final service = widget.service ?? ServicoFeed();
  List<Map<String, dynamic>> groups = [];
  String? error;
  bool carregado = false;
  bool _selecionandoClan = false;
  StreamSubscription<void>? sub;
  Timer? debounce;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    load();
    sub = service.observarGrupos().listen((_) {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 250), load);
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    debounce?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    final version = ++generation;
    try {
      final p = await service.pagina('strider_profile_clans', {
        'p_user': widget.user,
      });
      if (mounted && version == generation) {
        setState(() {
          groups = (p['items'] as List? ?? [])
              .map((v) => Map<String, dynamic>.from(v as Map))
              .toList();
          error = null;
          carregado = true;
        });
      }
    } catch (e) {
      if (mounted && version == generation) {
        setState(() {
          error = ServicoSocial.erro(e);
          carregado = true;
        });
      }
    }
  }

  Future<void> _abrir(Map<String, dynamic> grupo) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => TelaClan(clan: grupo, service: service),
    ),
  );

  Future<void> _selecionarClan() async {
    if (_selecionandoClan) return;
    setState(() => _selecionandoClan = true);
    try {
      final duracao = BotaoRelevo.duracaoSelecao(context);
      if (duracao > Duration.zero) await Future<void>.delayed(duracao);
      if (!mounted || ModalRoute.isCurrentOf(context) == false) return;
      final grupos = List.of(groups);
      if (grupos.isEmpty) return;
      if (grupos.length == 1) {
        await _abrir(grupos.single);
        return;
      }
      final selecionado = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final grupo in grupos)
                ListTile(
                  leading: molduraEquipadaClan(grupo) == null
                      ? const Icon(Icons.shield_outlined)
                      : AvatarClan(clan: grupo, radius: 17),
                  title: Text(grupo['name'] as String),
                  subtitle: LotacaoClanTexto(clan: grupo, compacto: true),
                  onTap: () => Navigator.pop(sheet, grupo),
                ),
            ],
          ),
        ),
      );
      if (mounted && selecionado != null) await _abrir(selecionado);
    } finally {
      if (mounted) setState(() => _selecionandoClan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.compacto) {
      final primeiro = groups.firstOrNull;
      return AtalhoPerfilQuadrado(
        icone: Icons.shield_outlined,
        titulo: 'Clã',
        visualPerfil: widget.visualPerfil,
        ativo: _selecionandoClan,
        cor: StriderUI.primary,
        subtitulo: primeiro != null
            ? "${primeiro['name']}\n${groups.length == 1 ? "${primeiro['members']}/20 membros" : "+${groups.length - 1} clãs"}"
            : !carregado
            ? 'Carregando…'
            : error == null
            ? 'Sem clã'
            : 'Tentar novamente',
        onTap: _selecionandoClan
            ? null
            : primeiro != null
            ? _selecionarClan
            : error == null
            ? null
            : load,
      );
    }
    return Column(
      children: [
        if (error != null)
          TextButton(
            onPressed: load,
            child: const TextoStrider('Atualizar clãs'),
          ),
        for (final g in groups)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: BotaoRelevo(
              onTap: () => _abrir(g),
              child: Row(
                children: [
                  const SizedBox(width: 18),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (molduraEquipadaClan(g) != null)
                          AvatarClan(clan: g, radius: 13)
                        else
                          const Icon(
                            Icons.shield_outlined,
                            color: StriderUI.emphasis,
                            size: 21,
                          ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Clã: ${g['name']} • ${g['members']}/20',
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 18),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Reads the existing persistent invitation state; never infers it from a tap.
class ConviteClanPerfil extends StatefulWidget {
  const ConviteClanPerfil({
    super.key,
    required this.id,
    required this.nome,
    required this.service,
  });
  final String id, nome;
  final ServicoFeed service;
  @override
  State<ConviteClanPerfil> createState() => _ConviteClanPerfilState();
}

class _ConviteClanPerfilState extends State<ConviteClanPerfil> {
  List<Map<String, dynamic>> groups = [];
  StreamSubscription<void>? rede, membros;
  Timer? debounce;
  bool busy = false;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    load();
    void refresh() {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 250), load);
    }

    rede = widget.service.observarRede().listen((_) => refresh());
    membros = widget.service.observarGrupos().listen((_) => refresh());
  }

  @override
  void dispose() {
    rede?.cancel();
    membros?.cancel();
    debounce?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    final version = ++generation;
    try {
      final page = await widget.service.pagina('strider_managed_clans', {
        'p_target': widget.id,
      });
      if (mounted && version == generation) {
        setState(
          () => groups = (page['items'] as List? ?? [])
              .map((v) => Map<String, dynamic>.from(v as Map))
              .toList(),
        );
      }
    } catch (_) {
      // Preserve confirmed state when offline; the sheet rechecks before sending.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty || widget.id == widget.service.owner) {
      return const SizedBox.shrink();
    }
    final joined = groups.any((g) => g['target_joined'] == true);
    final pending = groups.any((g) => g['invitation_pending'] == true);
    final full = groups.every((g) => !LotacaoClan.fromMap(g).podeEntrar);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          disabledForegroundColor: Colors.white70,
        ),
        onPressed: busy || joined || pending || full
            ? null
            : () async {
                setState(() => busy = true);
                try {
                  await convidarParaClan(
                    context,
                    id: widget.id,
                    nome: widget.nome,
                    service: widget.service,
                  );
                  await load();
                } finally {
                  if (mounted) setState(() => busy = false);
                }
              },
        icon: Icon(joined || pending ? Icons.check : Icons.shield_outlined),
        label: TextoStrider(
          joined
              ? 'Membro do seu clã'
              : pending
              ? 'Convite enviado'
              : full
              ? 'Grupo Lotado (Sem Vagas)'
              : 'Convidar para Clã',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

Future<void> convidarParaClan(
  BuildContext context, {
  required String id,
  required String nome,
  ServicoFeed? service,
}) async {
  final rede = service ?? ServicoFeed();
  try {
    final page = await rede.pagina('strider_managed_clans', {'p_target': id});
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _EscolherClanConvite(
        id: id,
        nome: nome,
        service: rede,
        groups: (page['items'] as List? ?? [])
            .map((v) => Map<String, dynamic>.from(v as Map))
            .toList(),
      ),
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
    }
  }
}

class _EscolherClanConvite extends StatefulWidget {
  const _EscolherClanConvite({
    required this.id,
    required this.nome,
    required this.service,
    required this.groups,
  });
  final String id, nome;
  final ServicoFeed service;
  final List<Map<String, dynamic>> groups;
  @override
  State<_EscolherClanConvite> createState() => _EscolherClanConviteState();
}

class _EscolherClanConviteState extends State<_EscolherClanConvite> {
  bool busy = false;
  String? error;
  StreamSubscription<void>? _invites, _members;
  Timer? _debounce;
  @override
  void initState() {
    super.initState();
    void refreshLater() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 250), refresh);
    }

    _invites = widget.service.observarRede().listen((_) => refreshLater());
    _members = widget.service.observarGrupos().listen((_) => refreshLater());
  }

  @override
  void dispose() {
    _invites?.cancel();
    _members?.cancel();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    try {
      final page = await widget.service.pagina('strider_managed_clans', {
        'p_target': widget.id,
      });
      if (mounted) {
        setState(() {
          widget.groups
            ..clear()
            ..addAll(
              (page['items'] as List? ?? []).map(
                (v) => Map<String, dynamic>.from(v as Map),
              ),
            );
        });
      }
    } catch (_) {
      /* Preserve the current selection until the next retry. */
    }
  }

  Future<void> invite(Map<String, dynamic> g) async {
    if (busy ||
        g['target_joined'] == true ||
        g['invitation_pending'] == true ||
        !LotacaoClan.fromMap(g).podeEntrar) {
      return;
    }
    setState(() => busy = true);
    try {
      await widget.service.chamar('strider_invite_connection', {
        'p_recipient': widget.id,
        'p_kind': 'clan',
        'p_target': g['id'],
      });
      if (mounted) setState(() => g['invitation_pending'] = true);
    } catch (e) {
      if (mounted) setState(() => error = ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Convidar ${widget.nome} para Clã',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (error != null) Text(error!),
          if (widget.groups.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: TextoStrider('Você não tem clãs para gerenciar.'),
            ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final g in widget.groups)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: PremiumCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(g['name']),
                          LotacaoClanTexto(clan: g, compacto: true),
                          TextButton(
                            onPressed:
                                busy ||
                                    g['target_joined'] == true ||
                                    g['invitation_pending'] == true ||
                                    !LotacaoClan.fromMap(g).podeEntrar
                                ? null
                                : () => invite(g),
                            child: Text(
                              g['target_joined'] == true
                                  ? 'Já faz parte do clã'
                                  : g['invitation_pending'] == true
                                  ? '✓ Convite Enviado'
                                  : LotacaoClan.fromMap(g).cheio
                                  ? 'Grupo Lotado (Sem Vagas)'
                                  : 'Convidar',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
