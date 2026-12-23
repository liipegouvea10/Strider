import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../convites_strider.dart';
import '../servico_feed.dart';
import '../servico_social.dart';
import '../ui/strider_ui.dart';
import 'tela_amigos.dart';

typedef _Dados = Map<String, dynamic>;

enum _Meta {
  distance('Distância', Icons.route_outlined),
  time('Tempo', Icons.timer_outlined),
  activities('Atividades', Icons.directions_run_outlined),
  days('Dias ativos', Icons.calendar_today_outlined);

  const _Meta(this.nome, this.icone);
  final String nome;
  final IconData icone;

  String formatar(num valor) => switch (this) {
    distance => '${NumberFormat('0.##', 'pt_BR').format(valor)} km',
    time => _formatarTempo(valor.toInt()),
    activities => '${valor.toInt()} ${valor == 1 ? 'atividade' : 'atividades'}',
    days => '${valor.toInt()} ${valor == 1 ? 'dia' : 'dias'}',
  };
}

String _formatarTempo(int segundos) {
  final horas = segundos ~/ 3600;
  final minutos = (segundos ~/ 60) % 60;
  final resto = segundos % 60;
  return [
    if (horas > 0) '$horas h',
    if (minutos > 0 || segundos == 0) '$minutos min',
    if (resto > 0) '$resto s',
  ].join(' ');
}

class _Desafio {
  _Desafio(this.dados);
  final _Dados dados;

  String get id => dados['id'] as String;
  String get titulo => dados['title'] as String;
  String get descricao => dados['description'] as String;
  _Meta get meta => _Meta.values.byName(dados['metric'] as String);
  num get alvo => dados['goal'] as num;
  num get progresso => dados['progress'] as num;
  bool get inscrito => dados['joined'] == true;
  bool get medalha => dados['earned_at'] != null;
  DateTime get inicio => DateTime.parse(dados['starts_at'] as String);
  DateTime get fim => DateTime.parse(dados['ends_at'] as String);
  bool get encerrado => !fim.isAfter(DateTime.now());
  bool get emBreve => inicio.isAfter(DateTime.now());
  String get periodo {
    final formatar = DateFormat('dd/MM/yyyy');
    String brasilia(DateTime data) =>
        formatar.format(data.toUtc().subtract(const Duration(hours: 3)));
    return '${brasilia(inicio)} a ${brasilia(fim.subtract(const Duration(seconds: 1)))}';
  }

  String get prazo {
    if (encerrado) return 'Encerrado';
    if (emBreve) return 'Em breve';
    final horas = fim.difference(DateTime.now()).inMinutes / 60;
    if (horas < 24) return 'Último dia';
    final dias = (horas / 24).ceil();
    return '$dias dias restantes';
  }
}

final _social = ServicoSocial();

Future<List<_Desafio>> _listar() async {
  final items =
      await _social.client
              .rpc('strider_challenges_list')
              .timeout(const Duration(seconds: 20))
          as List;
  return items.map((item) => _Desafio(_Dados.from(item as Map))).toList();
}

Future<void> abrirDesafio(BuildContext context, String id) => Navigator.of(
  context,
).push<void>(MaterialPageRoute(builder: (_) => _DetalheDesafio(id: id)));

Future<void> abrirCatalogoDesafios(
  BuildContext context, {
  bool medalhas = false,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => Scaffold(
      appBar: AppBar(
        title: Text(medalhas ? 'Medalhas de desafios' : 'Desafios'),
      ),
      body: CatalogoDesafios(medalhas: medalhas),
    ),
  ),
);

class AtalhoDesafioFeed extends StatefulWidget {
  const AtalhoDesafioFeed({super.key});

  @override
  State<AtalhoDesafioFeed> createState() => _AtalhoDesafioFeedState();
}

class _AtalhoDesafioFeedState extends State<AtalhoDesafioFeed> {
  late Future<List<_Desafio>> _items = _listar();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _items,
    builder: (context, snapshot) {
      final item = snapshot.data
          ?.where((d) => d.inscrito && !d.encerrado && !d.emBreve && !d.medalha)
          .firstOrNull;
      if (item == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: PremiumCard(
          borderColor: Colors.transparent,
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(item.meta.icone, color: StriderUI.activeText),
            title: Text(item.titulo),
            subtitle: Text(
              '${item.meta.formatar(item.progresso)} · ${item.prazo}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await abrirDesafio(context, item.id);
              if (mounted) setState(() => _items = _listar());
            },
          ),
        ),
      );
    },
  );
}

class CatalogoDesafios extends StatefulWidget {
  const CatalogoDesafios({super.key, this.medalhas = false, this.margem = 24});
  final bool medalhas;
  final double margem;

  @override
  State<CatalogoDesafios> createState() => _CatalogoDesafiosState();
}

class _CatalogoDesafiosState extends State<CatalogoDesafios> {
  late Future<List<_Desafio>> _items = _listar();
  bool _meus = false;
  _Meta? _meta;
  String? _cadencia;

  Future<void> _atualizar() async {
    setState(() => _items = _listar());
    try {
      await _items;
    } catch (_) {
      // O FutureBuilder mantém a ação de tentar de novo disponível.
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _items,
    builder: (context, snapshot) {
      if (snapshot.hasError) return _erro(_atualizar);
      final items = snapshot.data;
      if (items == null) return _carregando;
      final visiveis = items.where(
        (d) => widget.medalhas
            ? d.medalha
            : (_meus ? d.inscrito : !d.inscrito && !d.encerrado) &&
                  (_meta == null || d.meta == _meta) &&
                  (_cadencia == null || d.dados['cadence'] == _cadencia),
      );
      return RefreshIndicator(
        onRefresh: _atualizar,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(22, 14, 22, widget.margem),
          children: [
            if (!widget.medalhas) ...[_filtros(), const SizedBox(height: 14)],
            if (visiveis.isEmpty)
              Text(
                widget.medalhas
                    ? 'Suas medalhas conquistadas aparecem aqui.'
                    : _meus
                    ? 'Nenhum desafio seu com esses filtros.'
                    : 'Nenhum desafio disponível com esses filtros.',
              ),
            for (final d in visiveis)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: PremiumCard(
                  borderColor: Colors.transparent,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _medalha(d),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(d.titulo, style: _titulo),
                                Text(d.periodo, style: _secundario),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(d.descricao),
                      if (d.inscrito && !widget.medalhas) _Progresso(d),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: () async {
                          await abrirDesafio(context, d.id);
                          if (mounted) await _atualizar();
                        },
                        child: Text(
                          d.inscrito || d.medalha
                              ? 'Ver desafio'
                              : 'Participar',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _filtros() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 8,
        children: [
          ChoiceChip(
            label: const Text('Disponíveis'),
            selected: !_meus,
            onSelected: (_) => setState(() => _meus = false),
          ),
          ChoiceChip(
            label: const Text('Meus desafios'),
            selected: _meus,
            onSelected: (_) => setState(() => _meus = true),
          ),
        ],
      ),
      Wrap(
        spacing: 16,
        children: [
          DropdownButton<_Meta>(
            value: _meta,
            hint: const Text('Todas as metas'),
            items: [
              const DropdownMenuItem(child: Text('Todas as metas')),
              for (final m in _Meta.values)
                DropdownMenuItem(value: m, child: Text(m.nome)),
            ],
            onChanged: (m) => setState(() => _meta = m),
          ),
          DropdownButton<String>(
            value: _cadencia,
            hint: const Text('Todos os períodos'),
            items: const [
              DropdownMenuItem(child: Text('Todos os períodos')),
              DropdownMenuItem(value: 'week', child: Text('Semanal')),
              DropdownMenuItem(value: 'month', child: Text('Mensal')),
            ],
            onChanged: (p) => setState(() => _cadencia = p),
          ),
        ],
      ),
    ],
  );
}

const _titulo = TextStyle(fontSize: 19, fontWeight: FontWeight.w700);
const _secundario = TextStyle(color: StriderUI.secondary);
const _carregando = Center(child: CircularProgressIndicator());

Widget _erro(VoidCallback tentar) => Center(
  child: TextButton(
    onPressed: tentar,
    child: const Text('Carregar desafios novamente'),
  ),
);

Widget _medalha(_Desafio d) => Container(
  width: 52,
  height: 52,
  decoration: BoxDecoration(
    color: StriderUI.activeText.withValues(alpha: .12),
    borderRadius: BorderRadius.circular(16),
  ),
  child: Icon(
    d.medalha ? Icons.emoji_events_rounded : d.meta.icone,
    color: StriderUI.activeText,
    size: 26,
  ),
);

class _Progresso extends StatelessWidget {
  const _Progresso(this.d);
  final _Desafio d;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              '${d.meta.formatar(d.progresso)} de ${d.meta.formatar(d.alvo)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(d.prazo, style: _secundario),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: (d.progresso / d.alvo).clamp(0.0, 1.0),
          color: StriderUI.activeText,
          minHeight: 5,
          borderRadius: BorderRadius.circular(6),
        ),
      ],
    ),
  );
}

class _DetalheDesafio extends StatefulWidget {
  const _DetalheDesafio({required this.id});
  final String id;

  @override
  State<_DetalheDesafio> createState() => _DetalheDesafioState();
}

class _DetalheDesafioState extends State<_DetalheDesafio> {
  bool _seguindo = false;
  bool _ocupado = false;
  _Desafio? _atual;
  late Future<_Desafio?> _resultado = _buscar();

  Future<_Desafio?> _buscar() async {
    final r = await _social.client
        .rpc(
          'strider_challenge_detail',
          params: {'p_id': widget.id, 'p_following': _seguindo},
        )
        .timeout(const Duration(seconds: 20));
    return r == null ? null : _Desafio(_Dados.from(r as Map));
  }

  Future<void> _inscricao(bool entrar) async {
    if (_ocupado) return;
    if (!entrar) {
      final confirmou = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sair do desafio?'),
          content: const Text(
            'Sua posição sai do placar. Se voltar, seu progresso recomeça. Medalhas conquistadas ficam no perfil.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Continuar no desafio'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sair'),
            ),
          ],
        ),
      );
      if (confirmou != true || !mounted || _ocupado) return;
    }
    setState(() => _ocupado = true);
    try {
      await _social.client
          .rpc(
            'strider_challenge_membership',
            params: {'p_id': widget.id, 'p_join': entrar},
          )
          .timeout(const Duration(seconds: 20));
      if (mounted) setState(() => _resultado = _buscar());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível atualizar sua participação. Tente novamente.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _compartilhar(BuildContext origin, _Desafio d) async {
    final box = origin.findRenderObject();
    try {
      await SharePlus.instance.share(
        ShareParams(
          text:
              'Vem participar de ${d.titulo} no Strider!\n${ConvitesStrider.linkDesafio(d.id)}',
          sharePositionOrigin: box is RenderBox
              ? box.localToGlobal(Offset.zero) & box.size
              : null,
        ),
      );
    } catch (_) {
      if (origin.mounted) {
        ScaffoldMessenger.of(origin).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível abrir o compartilhamento.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Desafio')),
    body: FutureBuilder(
      future: _resultado,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          if (snapshot.hasError && _atual == null) {
            return _erro(() => setState(() => _resultado = _buscar()));
          }
          if (snapshot.hasData) _atual = snapshot.data;
          if (!snapshot.hasError && _atual == null) {
            return const Center(child: Text('Desafio indisponível.'));
          }
        }
        final d = _atual;
        if (d == null) return _carregando;
        final modalidades = (d.dados['sports'] as List)
            .map(
              (s) => switch (s) {
                'run' => 'Corrida livre',
                'walk' => 'Caminhada',
                'cycle' => 'Ciclismo',
                'trail' => 'Trilha',
                _ => s.toString(),
              },
            )
            .join(' · ');
        return ListView(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 32),
          children: [
            PremiumCard(
              borderColor: Colors.transparent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _medalha(d),
                  const SizedBox(height: 12),
                  Text(
                    d.titulo,
                    style: const TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(d.descricao),
                  const SizedBox(height: 10),
                  Text('${d.periodo} · ${d.prazo}', style: _secundario),
                  if (d.inscrito) _Progresso(d),
                  if (d.medalha)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text(
                        'Medalha conquistada',
                        style: TextStyle(color: StriderUI.activeText),
                      ),
                    ),
                  if (!d.inscrito && !d.encerrado)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: FilledButton(
                        onPressed:
                            _ocupado ||
                                snapshot.connectionState != ConnectionState.done
                            ? null
                            : () => _inscricao(true),
                        child: const Text('Participar'),
                      ),
                    ),
                ],
              ),
            ),
            if (d.inscrito) ...[
              const SizedBox(height: 24),
              const Text('Suas estatísticas', style: _titulo),
              const SizedBox(height: 10),
              Wrap(
                spacing: 14,
                runSpacing: 10,
                children: [
                  _metrica(
                    'Distância',
                    _Meta.distance.formatar(d.dados['km'] as num),
                  ),
                  _metrica(
                    'Tempo em movimento',
                    _Meta.time.formatar(d.dados['seconds'] as num),
                  ),
                  _metrica('Atividades', '${d.dados['activities']}'),
                  _metrica('Dias ativos', '${d.dados['days']}'),
                ],
              ),
            ],
            const SizedBox(height: 24),
            const Text('Classificação', style: _titulo),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final seguindo in [false, true])
                  ChoiceChip(
                    label: Text(seguindo ? 'Seguindo' : 'Geral'),
                    selected: _seguindo == seguindo,
                    onSelected: (_) => setState(() {
                      _seguindo = seguindo;
                      _resultado = _buscar();
                    }),
                  ),
              ],
            ),
            if (snapshot.hasError)
              _erro(() => setState(() => _resultado = _buscar()))
            else if (snapshot.connectionState != ConnectionState.done)
              const LinearProgressIndicator()
            else ...[
              if ((d.dados['ranking'] as List).isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    'Nenhuma atividade pública qualificada neste placar.',
                  ),
                ),
              for (final item in d.dados['ranking'] as List)
                _linha(d, _Dados.from(item as Map)),
            ],
            const SizedBox(height: 24),
            const Text('Regras e recompensa', style: _titulo),
            const SizedBox(height: 8),
            Text('Modalidades que contam\n$modalidades'),
            const SizedBox(height: 8),
            const Text(
              'As atividades sincronizadas contam a partir da sua inscrição, dentro do período do desafio no horário de Brasília. Atividades privadas contam para sua meta e medalha. Apenas atividades publicadas para todos entram no placar.',
            ),
            const SizedBox(height: 8),
            const Text(
              'Ao bater a meta, sua medalha aparece em Perfil → Troféus → Desafios.',
            ),
            const SizedBox(height: 14),
            Builder(
              builder: (origin) => OutlinedButton.icon(
                onPressed: () => _compartilhar(origin, d),
                icon: const Icon(
                  Icons.share_outlined,
                  color: StriderUI.activeText,
                ),
                label: const Text('Convidar amigos'),
              ),
            ),
            if (d.inscrito && !d.encerrado)
              TextButton(
                onPressed:
                    _ocupado || snapshot.connectionState != ConnectionState.done
                    ? null
                    : () => _inscricao(false),
                child: const Text('Sair do desafio'),
              ),
          ],
        );
      },
    ),
  );

  Widget _metrica(String nome, String valor) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(nome, style: _secundario),
      Text(valor, style: _titulo),
    ],
  );

  Widget _linha(_Desafio d, _Dados pessoa) {
    final id = pessoa['user_id'] as String;
    final eu = id == _social.uid;
    final posicao = pessoa['position'] as num;
    return Padding(
      padding: EdgeInsets.only(top: posicao > 10 ? 10 : 0),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$posicaoº',
              style: eu ? const TextStyle(color: StriderUI.activeText) : null,
            ),
            const SizedBox(width: 10),
            StriderAvatar(
              avatar: pessoa['avatar'] as String? ?? '🏃',
              radius: 17,
            ),
          ],
        ),
        title: Text(eu ? 'Você' : pessoa['nome'] as String? ?? 'Atleta'),
        trailing: Text(d.meta.formatar(pessoa['score'] as num)),
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => PerfilCorredor(id: id, service: ServicoFeed()),
          ),
        ),
      ),
    );
  }
}
