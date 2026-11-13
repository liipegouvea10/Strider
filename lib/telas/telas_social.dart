import 'dart:async';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../servico_social.dart';
import '../ui/strider_ui.dart';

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
  int? stake,
}) async {
  final id = duel ?? clan!;
  final tipo = duel != null ? 'duel' : 'clan';
  final url =
      'https://kmocmybjhlcqxwujfbsq.supabase.co/functions/v1/strider-public/invite?$tipo=$id';
  final text = duel != null
      ? 'Vai amarelar ou aceita ${stake == null
            ? 'o desafio'
            : stake == 0
            ? 'um duelo amistoso'
            : 'o duelo de $stake moedas'} no Strider? 🏃⚡\n$url'
      : 'Sua próxima equipe está no Strider. Vem correr com a gente! 🏃\n$url';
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
          const LinearProgressIndicator(color: StriderUI.cyan, minHeight: 2),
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
                        errorBuilder: (_, e, st) =>
                            const Center(child: Text('Story indisponível.')),
                      ),
                    )
                  : Center(
                      child: snapshot.hasError
                          ? const Text('Este story expirou.')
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
              child: const Text('PRÓXIMO →'),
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
  late final TextEditingController _name;
  late String _frame;
  String? _photo;
  bool _fotoAlterada = false;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.clan?['name'] as String?);
    _frame = widget.clan?['frame'] as String? ?? 'Neon';
    _photo = widget.clan?['photo_path'] as String?;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _foto() async {
    setState(() => _busy = true);
    try {
      final p = await ServicoSocial.instance.escolherFoto('clan');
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
    setState(() => _busy = true);
    try {
      await ServicoSocial.instance.comando('strider_save_clan', {
        'p_name': _name.text.trim(),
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
                ? StriderUI.cyan
                : _frame == 'Ouro'
                ? StriderUI.amber
                : StriderUI.green,
          ),
        ),
        TextButton.icon(
          onPressed: _busy ? null : _foto,
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Foto oficial do clã'),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _name,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Nome do clã'),
        ),
        const SizedBox(height: 24),
        const Text(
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
          accent: StriderUI.cyan,
          child: Text(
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

class TelaClan extends StatefulWidget {
  final Map<String, dynamic> clan;
  const TelaClan({super.key, required this.clan});
  @override
  State<TelaClan> createState() => _TelaClanState();
}

class _TelaClanState extends State<TelaClan> {
  String _period = 'week';
  Timer? _storyClock;
  bool _storyAtivo(Map m) =>
      m['story_expires_at'] != null &&
      DateTime.parse(m['story_expires_at'] as String).isAfter(DateTime.now());
  List<Map<String, dynamic>> _ranking = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
    _storyClock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _ranking.any((m) => m['story_expires_at'] != null)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _storyClock?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await ServicoSocial.instance.lista('strider_clan_ranking', {
        'p_clan': widget.clan['id'],
        'p_period': _period,
      });
      if (mounted) {
        setState(() {
          _ranking = r;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sair() async {
    if (_busy) return;
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sair do Clã'),
        content: const Text(
          'Tem certeza que deseja sair deste clã? Você perderá seu histórico atual com esta equipe.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('CANCELAR'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text(
              'SAIR',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ServicoSocial.instance.comando('strider_leave_clan', {
        'p_clan': widget.clan['id'],
      });
      if (!mounted) return;
      widget.clan['joined'] = false;
      widget.clan['can_manage'] = false;
      _ranking.clear();
      Navigator.pop(context, true);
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

  Future<void> _manage(Map m, String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ServicoSocial.instance.comando('strider_manage_member', {
        'p_clan': widget.clan['id'],
        'p_user': m['user_id'],
        'p_action': action,
      });
      await _load();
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
  Widget build(BuildContext context) {
    final c = widget.clan;
    final owner = c['owner_id'] == ServicoSocial.instance.uid;
    return Scaffold(
      appBar: AppBar(
        title: Text(c['name'] as String),
        actions: [
          IconButton(
            onPressed: () =>
                compartilharConvite(context, clan: c['id'] as String),
            icon: const Icon(Icons.ios_share),
          ),
          if (c['can_manage'] == true)
            IconButton(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => TelaClanForm(clan: c)),
                );
                if (context.mounted) Navigator.pop(context, true);
              },
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            PremiumCard(
              accent: StriderUI.cyan,
              child: Row(
                children: [
                  StriderAvatar(
                    avatar: c['photo_path'] == null
                        ? '⚡'
                        : 'photo:${c['photo_path']}',
                    radius: 34,
                    frame: StriderUI.cyan,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${c['members']} atletas',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 22,
                          ),
                        ),
                        Text(
                          'Liderança: ${c['owner_name']}',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (c['joined'] == true)
              OutlinedButton.icon(
                onPressed: _busy ? null : _sair,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: const BorderSide(color: Colors.redAccent),
                ),
                icon: const Icon(Icons.exit_to_app),
                label: const Text('Sair do Clã'),
              ),
            if (c['joined'] != true)
              FilledButton(
                onPressed: _busy
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        try {
                          await ServicoSocial.instance.comando(
                            'strider_join_clan',
                            {'p_clan': c['id']},
                          );
                          c['joined'] = true;
                          c['members'] = (c['members'] as num) + 1;
                          await _load();
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(ServicoSocial.erro(e))),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _busy = false);
                        }
                      },
                child: const Text('ENTRAR NESTE CLÃ'),
              ),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children:
                    {
                          'day': 'Diário',
                          'week': 'Semanal',
                          'month': 'Mensal',
                          'all': 'Total',
                        }.entries
                        .map(
                          (e) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(e.value),
                              selected: _period == e.key,
                              onSelected: (_) {
                                setState(() => _period = e.key);
                                _load();
                              },
                            ),
                          ),
                        )
                        .toList(),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'PLACAR INTERNO',
              style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2),
            ),
            const Text(
              'Pace ponderado pela distância · horário de Brasília',
              style: TextStyle(color: Colors.white38, fontSize: 10),
            ),
            const SizedBox(height: 16),
            if (_loading) const Center(child: CircularProgressIndicator()),
            if (_error != null) Text(_error!),
            ..._ranking.asMap().entries.map((entry) {
              final m = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: PremiumCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            '${entry.key + 1}'.padLeft(2, '0'),
                            style: const TextStyle(
                              color: StriderUI.cyan,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(width: 12),
                          GestureDetector(
                            onTap: !_storyAtivo(m)
                                ? null
                                : () async {
                                    final hub = await ServicoSocial.instance
                                        .hub();
                                    final list = (hub['stories'] as List)
                                        .where(
                                          (s) => s['owner_id'] == m['user_id'],
                                        )
                                        .map(
                                          (s) => Map<String, dynamic>.from(
                                            s as Map,
                                          ),
                                        )
                                        .toList();
                                    if (context.mounted && list.isNotEmpty) {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              TelaStory(stories: list),
                                        ),
                                      );
                                    }
                                  },
                            child: StriderAvatar(
                              avatar: m['avatar'] as String,
                              prestigio: (m['prestige'] as num?)?.toInt() ?? 0,
                              story: _storyAtivo(m),
                              radius: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m['name'] as String,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  m['role'] == 'owner'
                                      ? 'Líder'
                                      : m['role'] == 'manager'
                                      ? 'Co-gestor'
                                      : 'Membro',
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (owner && m['role'] != 'owner')
                            PopupMenuButton<String>(
                              enabled: !_busy,
                              onSelected: (a) => _manage(m, a),
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: m['role'] == 'manager'
                                      ? 'demote'
                                      : 'promote',
                                  child: Text(
                                    m['role'] == 'manager'
                                        ? 'Remover cargo'
                                        : 'Promover a co-gestor',
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Metrica(
                            (m['km'] as num).toStringAsFixed(1),
                            'km',
                            color: StriderUI.cyan,
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${m['runs']} corridas · ${tempoAtivo(m['seconds'] as num)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white54,
                                ),
                              ),
                              Text(
                                paceTexto(m['pace'] as num?),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class TelaCriarDuelo extends StatefulWidget {
  final List<Map<String, dynamic>> clans;
  const TelaCriarDuelo({super.key, required this.clans});
  @override
  State<TelaCriarDuelo> createState() => _TelaCriarDueloState();
}

class _TelaCriarDueloState extends State<TelaCriarDuelo> {
  final _id = const Uuid().v4();
  String _period = 'day';
  String? _clan;
  int _stake = 0;
  bool _busy = false;
  Future<void> _create() async {
    setState(() => _busy = true);
    try {
      final id = await ServicoSocial.instance.comando('strider_create_duel', {
        'p_period': _period,
        'p_stake': _stake,
        'p_clan': _clan,
        'p_id': _id,
      });
      if (!mounted) return;
      Navigator.pop(context, id);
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
    appBar: AppBar(title: const Text('Lance o desafio')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const PremiumCard(
          accent: StriderUI.cyan,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'QUEM VAI MAIS LONGE?',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
              ),
              SizedBox(height: 8),
              Text(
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
              child: Text('Individual · 1 × 1'),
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
        const Text(
          'DURAÇÃO',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children:
              {
                    'day': 'Diário · hoje',
                    'weekend': 'Fim de semana',
                    'week': 'Semanal · seg/sex',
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
        const SizedBox(height: 16),
        const Text(
          'MOEDAS VIRTUAIS EM JOGO',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [0, 50, 100, 250, 500, 1000]
              .map(
                (n) => ChoiceChip(
                  label: Text(n == 0 ? 'Amistoso' : '🪙 $n'),
                  selected: _stake == n,
                  onSelected: _busy ? null : (_) => setState(() => _stake = n),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 20),
        const Text(
          'Regras: maior distância vence. Empate devolve as moedas. Treinos precisam ser sincronizados antes do encerramento. Horário de Brasília.\n\nSe a janela escolhida ainda não começou, o aceite reserva a vaga e o placar começa na data indicada. Em clãs, a aposta sai da carteira do gestor que representa a equipe; o prêmio volta à carteira do gestor vencedor.',
          style: TextStyle(fontSize: 11, color: Colors.white54, height: 1.7),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _create,
          child: Text(_busy ? 'RESERVANDO…' : 'PUBLICAR NA ARENA'),
        ),
      ],
    ),
  );
}

class TelaDuelo extends StatefulWidget {
  final String id;
  const TelaDuelo({super.key, required this.id});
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
      final ds = await ServicoSocial.instance.lista('strider_duel_list', {
        'p_id': widget.id,
      });
      final hub = await ServicoSocial.instance.hub();
      if (mounted) {
        setState(() {
          _duel = ds.isEmpty ? null : ds.first;
          _clans = (hub['clans'] as List)
              .map((c) => Map<String, dynamic>.from(c as Map))
              .where((c) => c['can_manage'] == true)
              .toList();
          _error = ds.isEmpty ? 'Desafio não encontrado.' : null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = ServicoSocial.erro(e));
    }
  }

  Future<void> _action(bool accept) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('O confronto'),
        actions: [
          IconButton(
            onPressed: () => compartilharConvite(
              context,
              duel: widget.id,
              stake: _duel?['stake'] as int?,
            ),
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
                PremiumCard(
                  accent: StriderUI.cyan,
                  child: Column(
                    children: [
                      Text(
                        d['status'] == 'open'
                            ? 'VAGA ABERTA'
                            : d['status'] == 'active'
                            ? 'CONFRONTO ACEITO'
                            : d['status'] == 'draw'
                            ? 'EMPATE'
                            : d['status'] == 'finished'
                            ? 'FINALIZADO'
                            : 'CANCELADO',
                        style: const TextStyle(
                          color: StriderUI.cyan,
                          letterSpacing: 2,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        d['creator_name'] as String,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const Text(
                        'VS',
                        style: TextStyle(
                          color: Colors.white24,
                          fontWeight: FontWeight.w900,
                          fontSize: 30,
                        ),
                      ),
                      Text(
                        d['opponent_name'] as String,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Metrica(
                            (d['score_a'] as num).toStringAsFixed(2),
                            'km',
                            color: StriderUI.green,
                          ),
                          Metrica(
                            (d['score_b'] as num).toStringAsFixed(2),
                            'km',
                            color: StriderUI.cyan,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Text(
                        d['stake'] == 0
                            ? 'AMISTOSO'
                            : '🪙 ${d['stake']} por lado · prêmio ${(d['stake'] as num) * 2}',
                        style: const TextStyle(
                          color: StriderUI.amber,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Início: ${dataCurta(d['starts_at'] as String)}\nFim: ${dataCurta(d['ends_at'] as String)}\nHorário exibido no seu aparelho.',
                  style: const TextStyle(color: Colors.white54, height: 1.8),
                ),
                if (d['status'] == 'finished')
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      '🏆 ${d['winner_side'] == 0 ? d['creator_name'] : d['opponent_name']} venceu!',
                      style: const TextStyle(
                        color: StriderUI.amber,
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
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
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed:
                        _busy || (d['creator_clan'] != null && _clan == null)
                        ? null
                        : () => _action(true),
                    child: Text(_busy ? 'CONFIRMANDO…' : 'ACEITAR DESAFIO'),
                  ),
                ],
                if (d['status'] == 'open' &&
                    d['creator_id'] == ServicoSocial.instance.uid)
                  OutlinedButton(
                    onPressed: _busy ? null : () => _action(false),
                    child: const Text('CANCELAR E DEVOLVER MOEDAS'),
                  ),
                const SizedBox(height: 14),
                const Text(
                  'Só uma vaga. O aceite é confirmado pelo servidor. Empates devolvem as moedas; o resultado é apurado automaticamente após o fim.',
                  style: TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
    );
  }
}
