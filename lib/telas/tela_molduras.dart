import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../assinaturas/revenuecat_gateway.dart';
import '../servico_armazenamento.dart';
import '../servico_social.dart';
import '../ui/moldura_premium.dart';
import '../ui/strider_ui.dart';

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
  bool pacote = false, busy = false;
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

  @override
  Widget build(BuildContext context) {
    final km = (dados['kmTotal'] as num?) ?? 0;
    final atual = EstiloMoldura.obter(dados['molduraEquipada']).id;
    final itens = <Widget>[
      Wrap(
        spacing: 8,
        children: [
          for (final tipo in [false, true])
            ChoiceChip(
              label: Text(tipo ? 'Pacote Exclusivo' : 'Conquistas por Km'),
              selected: exclusivas == tipo,
              onSelected: (_) => setState(() => exclusivas = tipo),
            ),
        ],
      ),
      if (exclusivas && !pacote) ...[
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
          child: Text(
            preco == null
                ? 'R\$ 6,90 · Compra indisponível'
                : 'Adquirir as 6 molduras · $preco',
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
      if (mensagem != null) Text(mensagem!),
      for (final m in EstiloMoldura.catalogo.where(
        (e) => e.exclusiva == exclusivas,
      ))
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: StriderAvatar(
            avatar: widget.avatarPreview ?? dados['avatar'] ?? '🏃',
            frameId: m.id,
            radius: 26,
          ),
          title: Text(m.nome),
          subtitle: Text(
            m.id == atual
                ? 'Equipada'
                : m.liberada(km, pacote)
                ? 'Desbloqueada'
                : m.exclusiva
                ? 'Compra única ou assinatura PRO'
                : '${km.toStringAsFixed(1)} / ${m.km} km',
          ),
          trailing: Icon(
            m.id == atual
                ? Icons.check_circle
                : m.liberada(km, pacote)
                ? Icons.radio_button_unchecked
                : Icons.lock_outline,
            color: m.id == atual ? StriderUI.activeText : null,
          ),
          onTap: busy || dados.isEmpty || !m.liberada(km, pacote)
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
      appBar: AppBar(title: const TextoStrider('Molduras de perfil')),
      body: RefreshIndicator(
        onRefresh: carregar,
        child: ListView(padding: const EdgeInsets.all(18), children: itens),
      ),
    );
  }
}
