import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../assinaturas/revenuecat_gateway.dart';
import '../servico_armazenamento.dart';
import '../servico_social.dart';
import '../ui/moldura_premium.dart';
import '../ui/minha_conta.dart';
import 'tela_planos.dart';
import '../ui/feedback_strider.dart' show reduzirAnimacoes;
import '../ui/strider_ui.dart';

Iterable<EstiloMoldura> moldurasDaTela({required bool exclusivas}) =>
    EstiloMoldura.catalogo.where((m) => m.exclusiva == exclusivas);

class TelaMolduras extends StatefulWidget {
  const TelaMolduras({
    super.key,
    this.embutida = false,
    this.somenteInventario = false,
    this.avatarPreview,
    this.exclusivas = false,
    this.onEquipar,
  });
  final bool embutida, somenteInventario, exclusivas;
  final Future<void> Function()? onEquipar;
  final String? avatarPreview;
  @override
  State<TelaMolduras> createState() => _TelaMoldurasState();
}

class _TelaMoldurasState extends State<TelaMolduras> {
  late bool exclusivas = widget.exclusivas;
  late final conta = ServicoArmazenamento.contaAtual;
  Map<String, dynamic> dados = {};
  String? preco, mensagem;
  bool pacote = false, busy = false, _salvandoMovimento = false;
  bool _pacoteConsultado = false;
  final gateway = GatewayRevenueCat.instance;
  @override
  void initState() {
    super.initState();
    carregar();
  }

  Future<void> carregar() async {
    try {
      final d = await ServicoArmazenamento.carregarDados();
      if (!mounted || ServicoArmazenamento.contaAtual != conta) return;
      setState(() {
        dados = d;
        if (widget.somenteInventario) mensagem = null;
      });
      if (conta == 'visitante') return;
      final autorizado = await ServicoSocial.instance.client.rpc(
        'strider_my_frame_pack',
      );
      if (!mounted || ServicoArmazenamento.contaAtual != conta) return;
      setState(() {
        pacote = autorizado == true;
        _pacoteConsultado = true;
      });
      if (widget.somenteInventario) return;
      final valor = await gateway.precoPacote();
      if (!mounted || ServicoArmazenamento.contaAtual != conta) return;
      setState(() => preco = valor);
    } catch (_) {
      if (mounted && ServicoArmazenamento.contaAtual == conta) {
        setState(
          () => mensagem =
              'Não foi possível consultar o pacote. Puxe para atualizar.',
        );
      }
    }
  }

  Future<void> acao(Future<void> Function() tarefa) async {
    if (busy || ServicoArmazenamento.contaAtual != conta) return;
    setState(() {
      busy = true;
      mensagem = null;
    });
    try {
      await tarefa();
    } catch (e) {
      if (mounted) setState(() => mensagem = ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> equipar(EstiloMoldura m) async {
    if (conta == 'visitante') {
      await ServicoArmazenamento.salvarDados(
        nome: dados['nome'],
        avatar: dados['avatar'],
        moedas: dados['moedas'],
        nivel: dados['nivel'],
        xp: dados['xp'],
        kmTotal: dados['kmTotal'],
        corridas: dados['corridas'],
        molduraEquipada: m.id,
        moldurasCompradas: List<String>.from(dados['moldurasCompradas']),
      );
    } else {
      await ServicoArmazenamento.sincronizar();
      await ServicoSocial.instance.client.rpc(
        'strider_equip_frame',
        params: {'p_frame': m.id},
      );
      await ServicoArmazenamento.sincronizar();
    }
    if (mounted) await carregar();
    if (mounted) await widget.onEquipar?.call();
  }

  String get _avatar => widget.avatarPreview ?? dados['avatar'] ?? '🏃';

  Future<void> _alternarMovimento(bool animada) async {
    if (_salvandoMovimento) return;
    setState(() => _salvandoMovimento = true);
    var salvo = false;
    try {
      salvo = await PreferenciaMovimentoMolduras.selecionar(animada);
    } catch (_) {
      salvo = false;
    }
    if (!mounted) return;
    setState(() => _salvandoMovimento = false);
    if (!salvo) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextoStrider('Não foi possível salvar a preferência.'),
        ),
      );
    }
  }

  Future<void> _abrirOferta(Widget destino) async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => destino));
    if (!mounted || ServicoArmazenamento.contaAtual != conta) return;
    await carregar();
  }

  void _abrirPacote() => _abrirOferta(const TelaMolduras(exclusivas: true));

  Future<void> _visualizar(EstiloMoldura estilo) async {
    final oferecerPacote =
        widget.somenteInventario &&
        estilo.exclusiva &&
        !pacote &&
        _acessoConhecido;
    final abrirPacote = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: TextoStrider(estilo.nome, textAlign: TextAlign.center),
        content: Center(
          heightFactor: 1,
          child: StriderAvatar(avatar: _avatar, frameId: estilo.id, radius: 68),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const TextoStrider('Fechar'),
          ),
          if (oferecerPacote)
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const TextoStrider('Ver molduras'),
            ),
        ],
      ),
    );
    if (mounted && abrirPacote == true) _abrirPacote();
  }

  bool get _acessoConhecido => conta == 'visitante' || _pacoteConsultado;

  Widget _proximaConquista(num km, int meta) {
    final formato = NumberFormat(
      '#,##0.#',
      IdiomaInterface.de(context).languageCode,
    );
    final progresso = mensagemStrider(context, '{current} de {target} km', {
      'current': formato.format((km * 10).floor() / 10),
      'target': formato.format(meta),
    });
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 4,
            children: [
              const TextoStrider('Próxima conquista'),
              Text(
                progresso,
                style: const TextStyle(color: StriderUI.activeText),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (km / meta).clamp(0.0, 1.0),
              color: StriderUI.activeText,
              backgroundColor: StriderUI.surfaceRaised,
              semanticsLabel: mensagemStrider(context, 'Próxima conquista'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _gradeInventario(List<EstiloMoldura> molduras, num km, String atual) =>
      LayoutBuilder(
        builder: (context, constraints) {
          const intervalo = 10.0;
          final colunas = constraints.maxWidth >= 510 ? 3 : 2;
          final largura =
              (constraints.maxWidth - (colunas - 1) * intervalo) / colunas;
          return Wrap(
            spacing: intervalo,
            runSpacing: intervalo,
            children: [
              for (final moldura in molduras)
                SizedBox(
                  width: largura,
                  child: _itemInventario(moldura, km, atual),
                ),
            ],
          );
        },
      );

  Widget _itemInventario(EstiloMoldura moldura, num km, String atual) {
    final equipada = moldura.id == atual;
    final liberada = equipada || moldura.liberada(km, pacote);
    final verificando = moldura.exclusiva && !_acessoConhecido && !equipada;
    final estado = equipada
        ? 'Equipada'
        : liberada
        ? 'Desbloqueada'
        : verificando
        ? 'Acesso não confirmado'
        : 'Bloqueada';
    final cor = equipada ? StriderUI.activeText : StriderUI.secondary;

    return Material(
      color: StriderUI.surfaceRaised,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: equipada || !liberada
            ? () => _visualizar(moldura)
            : busy || dados.isEmpty
            ? null
            : () => acao(() => equipar(moldura)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SizedBox(
                    width: 24,
                    child: equipada
                        ? Icon(Icons.check_circle, size: 17, color: cor)
                        : liberada || verificando
                        ? null
                        : Icon(Icons.lock_outline, size: 16, color: cor),
                  ),
                  if (moldura.id != 'Padrao')
                    IconButton(
                      tooltip: mensagemStrider(context, 'Prévia da moldura'),
                      icon: const Icon(Icons.visibility_outlined, size: 17),
                      onPressed: () => _visualizar(moldura),
                    )
                  else
                    const SizedBox(height: 48),
                ],
              ),
              Opacity(
                opacity: liberada || moldura.exclusiva ? 1 : .48,
                child: StriderAvatar(
                  avatar: _avatar,
                  frameId: moldura.id,
                  radius: 26,
                ),
              ),
              const SizedBox(height: 8),
              TextoStrider(
                moldura.nome,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              TextoStrider(
                estado,
                textAlign: TextAlign.center,
                style: TextStyle(color: cor, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _inventario(num km, String atual) {
    final molduras = moldurasDaTela(exclusivas: exclusivas).toList();
    final proxima = molduras
        .where((m) => m.km != null && m.km! > km)
        .firstOrNull;
    // As seis exclusivas compartilham o mesmo acesso.
    final oferecer = exclusivas && _acessoConhecido && !pacote;
    return [
      if (!exclusivas && dados.isNotEmpty && proxima != null)
        _proximaConquista(km, proxima.km!)
      else
        const SizedBox(height: 16),
      if (oferecer) ...[
        ConviteProStrider.molduras(
          nome: dados['nome'] as String? ?? '',
          onAbrir: _abrirPacote,
          onPlanos: () => _abrirOferta(const TelaPlanos()),
        ),
        const SizedBox(height: 16),
      ],
      _gradeInventario(molduras, km, atual),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final km = (dados['kmTotal'] as num?) ?? 0;
    final atual = EstiloMoldura.obter(dados['molduraEquipada']).id;
    final vitrine = widget.exclusivas && !widget.somenteInventario;
    final itens = <Widget>[
      if (widget.somenteInventario)
        DefaultTabController(
          length: 2,
          initialIndex: exclusivas ? 1 : 0,
          child: TabBar(
            labelColor: StriderUI.activeText,
            unselectedLabelColor: StriderUI.secondary,
            indicatorColor: StriderUI.activeText,
            dividerColor: Colors.white12,
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            onTap: (index) => setState(() => exclusivas = index == 1),
            tabs: const [
              Tab(
                child: TextoStrider(
                  'Quilometragem',
                  textAlign: TextAlign.center,
                ),
              ),
              Tab(
                child: TextoStrider('Exclusivas', textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      if (widget.somenteInventario)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: PremiumCard(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: ValueListenableBuilder<bool>(
              valueListenable: PreferenciaMovimentoMolduras.atual,
              builder: (context, animada, _) {
                final reduzido = reduzirAnimacoes(context);
                return SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  secondary: const Icon(Icons.motion_photos_on_outlined),
                  activeThumbColor: StriderUI.activeText,
                  title: const TextoStrider('Molduras animadas'),
                  subtitle: TextoStrider(
                    reduzido
                        ? 'Redução de movimento ativada no aparelho'
                        : animada
                        ? 'Em movimento'
                        : 'Estáticas',
                  ),
                  value: animada && !reduzido,
                  onChanged: reduzido || _salvandoMovimento
                      ? null
                      : _alternarMovimento,
                );
              },
            ),
          ),
        ),
      if (widget.somenteInventario) ...[
        if (mensagem != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TextoStrider(mensagem!),
          ),
        ..._inventario(km, atual),
      ],
      if (!widget.somenteInventario && !vitrine)
        Wrap(
          spacing: 8,
          children: [
            for (final tipo in [false, true])
              ChoiceChip(
                label: TextoStrider(
                  tipo ? 'Pacote Exclusivo' : 'Conquistas por Km',
                ),
                selected: exclusivas == tipo,
                onSelected: (_) => setState(() => exclusivas = tipo),
              ),
          ],
        ),
      if (vitrine && pacote)
        const Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: TextoStrider(
            'Pacote adquirido. Escolha sua moldura no inventário do perfil.',
          ),
        ),
      if (exclusivas && !pacote && !widget.somenteInventario) ...[
        FilledButton(
          onPressed: busy || preco == null
              ? null
              : () => acao(() async {
                  final r = await gateway.comprarPacote();
                  if (r == ResultadoCompra.cancelada) return;
                  if (r == ResultadoCompra.pendente) {
                    if (mounted) {
                      setState(() => mensagem = 'Pagamento pendente.');
                    }
                    return;
                  }
                  await gateway.atualizar();
                  if (mounted) await carregar();
                  if (mounted && !pacote) {
                    setState(
                      () => mensagem =
                          'Compra recebida. Aguardando confirmação da loja.',
                    );
                  }
                }),
          child: preco == null
              ? const TextoStrider(r'R$ 6,90 · Compra indisponível')
              : Text(
                  mensagemStrider(context, 'Adquirir as 6 molduras · {price}', {
                    'price': preco!,
                  }),
                ),
        ),
        if (conta != 'visitante')
          TextButton(
            onPressed: busy
                ? null
                : () => acao(() async {
                    await gateway.restaurar();
                    await gateway.atualizar();
                    if (mounted) await carregar();
                  }),
            child: const TextoStrider('Restaurar compra'),
          ),
      ],
      if (!widget.somenteInventario && mensagem != null)
        TextoStrider(mensagem!),
      if (!widget.somenteInventario)
        for (final m in moldurasDaTela(exclusivas: exclusivas))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: StriderAvatar(avatar: _avatar, frameId: m.id, radius: 26),
            title: TextoStrider(m.nome),
            subtitle: TextoStrider(
              vitrine
                  ? (pacote ? 'Disponível no inventário' : 'Incluída no pacote')
                  : m.id == atual
                  ? 'Equipada'
                  : m.liberada(km, pacote)
                  ? 'Desbloqueada'
                  : m.exclusiva
                  ? 'Compra única ou assinatura PRO'
                  : '${km.toStringAsFixed(1)} / ${m.km} km',
            ),
            trailing: vitrine
                ? const Icon(Icons.chevron_right)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (m.id != 'Padrao')
                        IconButton(
                          tooltip: mensagemStrider(
                            context,
                            'Prévia da moldura',
                          ),
                          icon: const Icon(Icons.visibility_outlined, size: 19),
                          onPressed: () => _visualizar(m),
                        ),
                      Icon(
                        m.id == atual
                            ? Icons.check_circle
                            : m.liberada(km, pacote)
                            ? Icons.radio_button_unchecked
                            : Icons.lock_outline,
                        color: m.id == atual ? StriderUI.activeText : null,
                      ),
                    ],
                  ),
            onTap: vitrine
                ? () => _visualizar(m)
                : busy || dados.isEmpty || !m.liberada(km, pacote)
                ? null
                : () => acao(() => equipar(m)),
          ),
    ];
    if (widget.embutida) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: itens,
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: TextoStrider(
          widget.somenteInventario
              ? 'Inventário de molduras'
              : vitrine
              ? 'Pacote de Molduras'
              : 'Molduras de perfil',
        ),
      ),
      body: RefreshIndicator(
        onRefresh: carregar,
        child: ListView(padding: const EdgeInsets.all(18), children: itens),
      ),
    );
  }
}
