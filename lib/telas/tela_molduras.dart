import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../assinaturas/revenuecat_gateway.dart';
import '../servico_armazenamento.dart';
import '../servico_social.dart';
import '../ui/moldura_premium.dart';
import '../ui/feedback_strider.dart' show reduzirAnimacoes;
import '../ui/strider_ui.dart';

Iterable<EstiloMoldura> moldurasDaTela({
  required bool inventario,
  required bool exclusivas,
  required num km,
  required bool pacote,
}) => EstiloMoldura.catalogo.where(
  (m) => inventario ? m.liberada(km, pacote) : m.exclusiva == exclusivas,
);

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
      setState(() => dados = d);
      if (conta == 'visitante') return;
      final autorizado = await ServicoSocial.instance.client.rpc(
        'strider_my_frame_pack',
      );
      if (!mounted || ServicoArmazenamento.contaAtual != conta) return;
      setState(() => pacote = autorizado == true);
      if (widget.somenteInventario) return;
      final valor = await gateway.precoPacote();
      if (!mounted || ServicoArmazenamento.contaAtual != conta) return;
      setState(() => preco = valor);
    } catch (_) {
      if (mounted) {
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

  Future<void> _visualizar(EstiloMoldura estilo) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: TextoStrider(estilo.nome, textAlign: TextAlign.center),
      content: Center(
        heightFactor: 1,
        child: StriderAvatar(avatar: _avatar, frameId: estilo.id, radius: 76),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const TextoStrider('Fechar'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final km = (dados['kmTotal'] as num?) ?? 0;
    final atual = EstiloMoldura.obter(dados['molduraEquipada']).id;
    final vitrine = widget.exclusivas && !widget.somenteInventario;
    final itens = <Widget>[
      if (widget.somenteInventario)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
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
      if (mensagem != null) TextoStrider(mensagem!),
      for (final m in moldurasDaTela(
        inventario: widget.somenteInventario,
        exclusivas: exclusivas,
        km: km,
        pacote: pacote,
      ))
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
                        tooltip: mensagemStrider(context, 'Prévia da moldura'),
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
