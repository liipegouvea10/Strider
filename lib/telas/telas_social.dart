import '../ui/cores_strider.dart';
import '../convites_strider.dart';
import 'package:strider/l10n/texto_strider.dart';
import '../ui/aviso_duelo.dart';
import 'detalhes_clan.dart';
import '../ui/cronometro_duelo.dart';
import 'historico_duelos.dart';
import 'dart:async';
import 'tela_amigos.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../servico_social.dart';
import '../ui/strider_ui.dart';
import '../social/desafiar_corredor.dart';
import '../servico_feed.dart';
import '../social/termos_strider.dart';

String tempoAtivo(num n) {
  final s = n.toInt();
  return '${s ~/ 3600}h ${(s % 3600) ~/ 60}min';
}

String paceTexto(num? n) {
  if (n == null || n <= 0) return '—';
  final s = n.round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')} /km';
}

String dataCurta(String value) {
  final d = DateTime.parse(value).toLocal();
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

Future<void> compartilharConvite(
  BuildContext context, {
  String? duel,
  String? clan,
}) async {
  final id = duel ?? clan!;
  final tipo = duel != null ? 'duel' : 'clan';
  final url = duel != null
      ? ConvitesStrider.linkDuelo(duel).toString()
      : 'https://kmocmybjhlcqxwujfbsq.supabase.co/functions/v1/strider-public/invite?$tipo=$id';
  final text = duel != null
      ? 'Vai amarelar ou aceita um duelo amistoso no Strider? 🏃⚡\n$url'
      : 'Sua próxima equipe está no Strider. Vem correr com a gente! 🏃\n$url';
  if (duel != null &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android) {
    try {
      final opened = await const MethodChannel(
        'strider/invites',
      ).invokeMethod<bool>('shareDuel', {'text': text});
      if (opened == true) return;
    } on MissingPluginException {
      // Older builds still use the standard share sheet.
    }
  }
  if (!context.mounted) return;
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

class TelaStory extends StatefulWidget {
  final List<Map<String, dynamic>> stories;
  const TelaStory({super.key, required this.stories});
  @override
  State<TelaStory> createState() => _TelaStoryState();
}

class _TelaStoryState extends State<TelaStory> {
  int _index = 0;
  Timer? _timer;
  DateTime get _fim =>
      DateTime.parse(widget.stories[_index]['expires_at'] as String);
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!_fim.isAfter(DateTime.now())) {
        if (_index < widget.stories.length - 1) {
          setState(() => _index++);
        } else {
          Navigator.pop(context);
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.stories[_index];
    return Scaffold(
      appBar: AppBar(
        title: Text(s['name'] as String),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 20),
              child: Text('${_index + 1}/${widget.stories.length}'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          const LinearProgressIndicator(
            color: StriderUI.secondary,
            minHeight: 2,
          ),
          Expanded(
            child: FutureBuilder<String>(
              future: ServicoSocial.instance.url(
                s['path'] as String,
                expiresAt: _fim,
              ),
              builder: (context, snapshot) => snapshot.hasData
                  ? InteractiveViewer(
                      child: Image.network(
                        snapshot.data!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, e, st) => const Center(
                          child: TextoStrider('Story indisponível.'),
                        ),
                      ),
                    )
                  : Center(
                      child: snapshot.hasError
                          ? const TextoStrider('Este story expirou.')
                          : const CircularProgressIndicator(),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Disponível até ${dataCurta(s['expires_at'] as String)}',
              style: const TextStyle(color: Colors.white54),
            ),
          ),
          if (_index < widget.stories.length - 1)
            TextButton(
              onPressed: () => setState(() => _index++),
              child: const TextoStrider('PRÓXIMO →'),
            ),
        ],
      ),
    );
  }
}

class TelaClanForm extends StatefulWidget {
  final Map<String, dynamic>? clan;
  const TelaClanForm({super.key, this.clan});
  @override
  State<TelaClanForm> createState() => _TelaClanFormState();
}

class _TelaClanFormState extends State<TelaClanForm> {
  final _requestId = const Uuid().v4();
  late final TextEditingController _name, _cidade, _bairro, _descricao;
  late String _frame;
  String? _photo;
  bool _fotoAlterada = false;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.clan?['name'] as String?);
    _cidade = TextEditingController(text: widget.clan?['city'] as String?);
    _bairro = TextEditingController(
      text: widget.clan?['neighborhood'] as String?,
    );
    _descricao = TextEditingController(
      text: widget.clan?['description'] as String?,
    );
    _frame = widget.clan?['frame'] as String? ?? 'Neon';
    _photo = widget.clan?['photo_path'] as String?;
  }

  @override
  void dispose() {
    _name.dispose();
    _cidade.dispose();
    _bairro.dispose();
    _descricao.dispose();
    super.dispose();
  }

  Future<void> _foto() async {
    setState(() => _busy = true);
    try {
      final social = ServicoSocial.instance;
      final conta = social.client.auth.currentUser?.id;
      if (!await aceitarTermosComunidade(context, conta) ||
          !mounted ||
          social.client.auth.currentUser?.id != conta) {
        return;
      }
      final p = await social.escolherFoto('clan');
      if (mounted && p != null) {
        setState(() {
          _photo = p;
          _fotoAlterada = true;
        });
      }
    } catch (e) {
      _erro(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _erro(Object e) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 3) {
      _erro(StateError('O nome precisa ter pelo menos 3 letras.'));
      return;
    }
    if (_bairro.text.trim().isNotEmpty && _cidade.text.trim().isEmpty) {
      _erro(StateError(mensagemStrider(context, 'Informe a cidade.')));
      return;
    }
    setState(() => _busy = true);
    try {
      await ServicoSocial.instance.comando('strider_save_clan_profile', {
        'p_name': _name.text.trim(),
        'p_city': _cidade.text.trim(),
        'p_neighborhood': _bairro.text.trim(),
        'p_description': _descricao.text.trim(),
        'p_photo': widget.clan == null || _fotoAlterada ? _photo : null,
        'p_frame': _frame,
        'p_id': widget.clan?['id'] ?? _requestId,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      _erro(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.clan == null ? 'Crie sua equipe' : 'Identidade do clã',
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: StriderAvatar(
            avatar: _photo == null ? '⚡' : 'photo:$_photo',
            radius: 58,
            frame: _frame == 'Cyber'
                ? StriderUI.secondary
                : _frame == 'Ouro'
                ? StriderUI.emphasis
                : StriderUI.primary,
          ),
        ),
        TextButton.icon(
          onPressed: _busy ? null : _foto,
          icon: const Icon(Icons.photo_library_outlined),
          label: const TextoStrider('Foto oficial do clã'),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _name,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Nome do clã'),
        ),
        TextField(
          controller: _cidade,
          maxLength: 80,
          decoration: InputDecoration(
            labelText: mensagemStrider(context, 'Cidade (opcional)'),
          ),
        ),
        TextField(
          controller: _bairro,
          maxLength: 80,
          decoration: InputDecoration(
            labelText: mensagemStrider(context, 'Bairro (opcional)'),
          ),
        ),
        TextField(
          controller: _descricao,
          maxLength: 500,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: mensagemStrider(context, 'Descrição do clã (opcional)'),
          ),
        ),
        const SizedBox(height: 24),
        const TextoStrider(
          'MOLDURA DA EQUIPE',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 2),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: ['Neon', 'Cyber', 'Ouro']
              .map(
                (f) => ChoiceChip(
                  label: Text(f),
                  selected: _frame == f,
                  onSelected: _busy ? null : (_) => setState(() => _frame = f),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 32),
        const PremiumCard(
          accent: StriderUI.secondary,
          child: TextoStrider(
            'Uma equipe. Um líder. Até três co-gestores.\nO líder define quem pode gerenciar e abrir desafios.',
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'SALVANDO…' : 'SALVAR CLÃ'),
        ),
      ],
    ),
  );
}

class TelaClan extends StatelessWidget {
  const TelaClan({super.key, required this.clan, this.service});
  final Map<String, dynamic> clan;
  final ServicoFeed? service;
  @override
  Widget build(BuildContext context) =>
      DetalhesClan(clan: clan, service: service);
}

class TelaCriarDuelo extends StatefulWidget {
  final List<Map<String, dynamic>> clans;
  const TelaCriarDuelo({
    super.key,
    required this.clans,
    this.paraConvite = false,
  });
  final bool paraConvite;
  @override
  State<TelaCriarDuelo> createState() => _TelaCriarDueloState();
}

class _TelaCriarDueloState extends State<TelaCriarDuelo> {
  final _id = const Uuid().v4();
  String _period = 'day';
  String? _clan;
  bool _busy = false;
  String? _erroCriacao;
  Future<void> _create() async {
    setState(() {
      _busy = true;
      _erroCriacao = null;
    });
    try {
      final id = await ServicoSocial.instance.comando('strider_create_duel', {
        'p_period': _period,
        'p_stake': 0,
        'p_clan': _clan,
        'p_id': _id,
      });
      if (!mounted) return;
      Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() => _erroCriacao = ServicoSocial.erro(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: TextoStrider(
        widget.paraConvite
            ? 'Criar duelo para compartilhar'
            : 'Lance o desafio',
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const PremiumCard(
          accent: StriderUI.secondary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextoStrider(
                'QUEM VAI MAIS LONGE?',
                style: TextStyle(
                  fontFamily: StriderUI.font,
                  fontFeatures: [FontFeature.tabularFigures()],
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 8),
              TextoStrider(
                'A primeira pessoa que aceitar garante a vaga.',
                style: TextStyle(color: Colors.white54),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        DropdownButtonFormField<String>(
          initialValue: _clan,
          decoration: const InputDecoration(labelText: 'Representar'),
          items: [
            const DropdownMenuItem<String>(
              value: null,
              child: TextoStrider('Individual · 1 × 1'),
            ),
            ...widget.clans
                .where((c) => c['can_manage'] == true)
                .map(
                  (c) => DropdownMenuItem<String>(
                    value: c['id'] as String,
                    child: Text(c['name'] as String),
                  ),
                ),
          ],
          onChanged: _busy ? null : (v) => setState(() => _clan = v),
        ),
        const SizedBox(height: 24),
        const TextoStrider(
          'DURAÇÃO',
          style: TextStyle(
            fontFamily: StriderUI.font,
            fontFeatures: [FontFeature.tabularFigures()],
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children:
              {
                    'day': 'Diário',
                    'weekend': 'Fim de semana',
                    'week': 'Semanal',
                    'month': 'Mensal',
                  }.entries
                  .map(
                    (e) => ChoiceChip(
                      label: Text(e.value),
                      selected: _period == e.key,
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _period = e.key),
                    ),
                  )
                  .toList(),
        ),
        const SizedBox(height: 20),
        const TextoStrider(
          'A contagem começa no aceite: Diário 24h, Semanal 7 dias, Mensal 30 dias. Fim de semana termina no domingo às 23h59 (Brasília). Sincronize seus treinos antes do encerramento.',
          style: TextStyle(fontSize: 11, color: Colors.white54, height: 1.7),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _create,
          child: TextoStrider(
            _busy
                ? 'RESERVANDO…'
                : widget.paraConvite
                ? 'Publicar e gerar link'
                : 'PUBLICAR NA ARENA',
          ),
        ),
        if (_erroCriacao != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: AvisoDuelo(_erroCriacao!),
          ),
        if (_clan == null && !widget.paraConvite) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    final pessoa = await Navigator.push<Map<String, dynamic>>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TelaAmigos(
                          escopo: 'following',
                          selecionarCorredor: true,
                        ),
                      ),
                    );
                    if (pessoa != null && context.mounted) {
                      await desafiarCorredor(
                        context,
                        id: pessoa['id'],
                        nome: pessoa['name'],
                        service: ServicoFeed(),
                      );
                    }
                  },
            icon: const Icon(Icons.person_add_alt_1),
            label: const TextoStrider('CONVIDAR SEGUIDOR'),
          ),
        ],
      ],
    ),
  );
}

class TelaDuelo extends StatefulWidget {
  final String id;
  const TelaDuelo({super.key, required this.id, this.porLink = false});
  final bool porLink;
  @override
  State<TelaDuelo> createState() => _TelaDueloState();
}

class _TelaDueloState extends State<TelaDuelo> {
  Map<String, dynamic>? _duel;
  List<Map<String, dynamic>> _clans = [];
  String? _clan;
  String? _error;
  bool _busy = false;
  Timer? _timer;
  RealtimeChannel? _live;
  bool _resultadoAberto = false;
  String? _clockServerNow;
  bool _finalizing = false;
  bool _clockExpired = false;
  @override
  void initState() {
    super.initState();
    _load();
    _live = ServicoSocial.instance.client
        .channel('strider-duel-${widget.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'strider_duels',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.id,
          ),
          callback: (_) {
            if (mounted) _load();
          },
        )
        .subscribe();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _live?.unsubscribe();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      var ds = await ServicoSocial.instance.lista('strider_duel_list', {
        'p_id': widget.id,
      });
      final hub = await ServicoSocial.instance.hub();
      final serverNow = DateTime.tryParse(hub['server_now'] as String? ?? '');
      if (ds.isNotEmpty &&
          ds.first['status'] == 'active' &&
          serverNow != null &&
          !DateTime.parse(ds.first['ends_at']).isAfter(serverNow)) {
        await ServicoSocial.instance.client.rpc(
          'strider_finalize_duel',
          params: {'p_id': widget.id},
        );
        ds = await ServicoSocial.instance.lista('strider_duel_list', {
          'p_id': widget.id,
        });
      }
      if (mounted) {
        setState(() {
          _clockServerNow = hub['server_now'] as String?;

          _duel = ds.isEmpty ? null : ds.first;
          _clans = (hub['clans'] as List)
              .map((c) => Map<String, dynamic>.from(c as Map))
              .where((c) => c['can_manage'] == true)
              .toList();
          _error = ds.isEmpty ? 'Desafio não encontrado.' : null;
        });
        if (!_resultadoAberto &&
            _duel != null &&
            ['finished', 'draw'].contains(_duel!['status'])) {
          _resultadoAberto = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => AcompanharDuelo(id: widget.id),
                ),
              );
            }
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = ServicoSocial.erro(e));
    }
  }

  Future<void> _finalizar() async {
    if (_finalizing) return;
    _finalizing = true;
    if (mounted) setState(() => _clockExpired = true);
    try {
      await ServicoSocial.instance.client.rpc(
        'strider_finalize_duel',
        params: {'p_id': widget.id},
      );
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = ServicoSocial.erro(e));
    } finally {
      _finalizing = false;
    }
  }

  Future<void> _action(bool accept) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (!accept) {
        final convite = _duel?['invited_user'] != null;
        final confirmou = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: TextoStrider(
              convite ? 'Cancelar convite' : 'CANCELAR DESAFIO',
            ),
            content: const TextoStrider(
              'Depois de cancelar, ninguém poderá aceitar este desafio.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const TextoStrider('Voltar'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                child: const TextoStrider('Confirmar cancelamento'),
              ),
            ],
          ),
        );
        if (confirmou != true || !mounted) return;
      }
      await ServicoSocial.instance.comando(
        accept ? 'strider_accept_duel' : 'strider_cancel_duel',
        {'p_duel': widget.id, if (accept) 'p_clan': _clan},
      );
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
      await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _duel;
    final aberto = d?['status'] == 'open';
    return Scaffold(
      appBar: AppBar(
        title: const TextoStrider('O confronto'),
        actions: [
          if (d?['status'] == 'open' &&
              d?['creator_id'] == ServicoSocial.instance.uid)
            IconButton(
              tooltip: 'Convidar conexão',
              icon: const Icon(Icons.group_add_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => TelaAmigos(
                    escopo: 'following',
                    tipoConvite: 'duel',
                    alvoConvite: widget.id,
                  ),
                ),
              ),
            ),

          IconButton(
            onPressed: () => compartilharConvite(context, duel: widget.id),
            icon: const Icon(Icons.ios_share),
          ),
        ],
      ),
      body: d == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Text(_error!),
            )
          : ListView(
              padding: const EdgeInsets.all(24),
              children: [
                if (_error != null)
                  TextButton(
                    onPressed: _load,
                    child: Text('$_error · Tentar novamente'),
                  ),
                PremiumCard(
                  borderColor: Colors.transparent,
                  child: Column(
                    children: [
                      TextoStrider(
                        aberto
                            ? (d['invited_user'] == null
                                  ? 'VAGA ABERTA'
                                  : 'CONVITE PRIVADO')
                            : d['status'] == 'active'
                            ? 'CONFRONTO ACEITO'
                            : d['status'] == 'draw'
                            ? 'EMPATE'
                            : d['status'] == 'finished'
                            ? 'FINALIZADO'
                            : 'CANCELADO',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: StriderUI.secondary,
                          fontSize: 11,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ArenaDueloCard(
                        duelo: d,
                        ladoDaConta: ladoDaContaNoDuelo(
                          d,
                          ServicoSocial.instance.uid,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "${mensagemStrider(context, modalidadeDuelo(d['period']))} · ${mensagemStrider(context, 'Maior distância vence')}",
                        textAlign: TextAlign.center,
                      ),
                      if (aberto)
                        const Padding(
                          padding: EdgeInsets.only(top: 7),
                          child: TextoStrider(
                            'A contagem começa no aceite',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: StriderUI.secondary,
                              fontSize: 12,
                            ),
                          ),
                        )
                      else
                        CronometroDuelo(
                          endsAt: d['ends_at'],
                          status: d['status'],
                          serverNow: _clockServerNow,
                          onExpired: _finalizar,
                        ),
                    ],
                  ),
                ),
                if (['active', 'finished', 'draw'].contains(d['status']))
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: FilledButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => AcompanharDuelo(id: widget.id),
                        ),
                      ),
                      icon: const Icon(Icons.insights),
                      label: Text(
                        (['finished', 'draw'].contains(d['status']) ||
                                _clockExpired)
                            ? 'Ver Resultado do Duelo'
                            : 'Acompanhar Progresso do Duelo',
                      ),
                    ),
                  ),
                if (!aberto) ...[
                  const SizedBox(height: 20),
                  Text(
                    'Início: ${dataCurta(d['starts_at'] as String)}\nFim: ${dataCurta(d['ends_at'] as String)}\nHorário exibido no seu aparelho.',
                    style: const TextStyle(
                      color: StriderUI.secondary,
                      height: 1.65,
                    ),
                  ),
                ],
                if (d['status'] == 'finished')
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      '🏆 ${d['winner_side'] == 0 ? d['creator_name'] : d['opponent_name']} venceu!',
                      style: const TextStyle(
                        fontFamily: StriderUI.font,
                        fontFeatures: [FontFeature.tabularFigures()],
                        color: StriderUI.emphasis,
                        fontWeight: FontWeight.w700,
                        fontSize: 20,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                if (d['status'] == 'open' &&
                    d['creator_id'] != ServicoSocial.instance.uid) ...[
                  if (d['creator_clan'] != null)
                    DropdownButtonFormField<String>(
                      initialValue: _clan,
                      decoration: const InputDecoration(
                        labelText: 'Clã que você representa',
                      ),
                      items: _clans
                          .where((c) => c['id'] != d['creator_clan'])
                          .map(
                            (c) => DropdownMenuItem<String>(
                              value: c['id'] as String,
                              child: Text(c['name'] as String),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _clan = v),
                    ),
                  if (d['creator_clan'] != null) const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: verdeStrider,
                      foregroundColor: Colors.black,
                    ),
                    onPressed:
                        _busy || (d['creator_clan'] != null && _clan == null)
                        ? null
                        : () => _action(true),
                    child: TextoStrider(
                      _busy ? 'CONFIRMANDO…' : 'ACEITAR DESAFIO',
                    ),
                  ),
                  if (widget.porLink && d['invited_user'] == null)
                    TextButton(
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      child: const TextoStrider('Agora não'),
                    ),
                  if (d['creator_id'] is String) ...[
                    const SizedBox(height: 16),
                    ResumoHistoricoDuelos(user: d['creator_id'] as String),
                  ],
                ],
                if (d['status'] == 'open' &&
                    d['creator_id'] == ServicoSocial.instance.uid)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(side: BorderSide.none),
                    onPressed: _busy ? null : () => _action(false),
                    child: TextoStrider(
                      d['invited_user'] == null
                          ? 'CANCELAR DESAFIO'
                          : 'Cancelar convite',
                    ),
                  ),
              ],
            ),
    );
  }
}
