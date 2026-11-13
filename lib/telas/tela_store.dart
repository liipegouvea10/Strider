import 'package:flutter/material.dart';
import '../assinaturas/revenuecat_gateway.dart';
import '../economia_strider.dart';
import '../servico_armazenamento.dart';
import '../ui/strider_ui.dart';
import 'tela_molduras.dart';
import 'tela_planos.dart';

class TelaStore extends StatefulWidget {
  const TelaStore({super.key});
  @override
  State<TelaStore> createState() => _TelaStoreState();
}

class _TelaStoreState extends State<TelaStore> {
  final _gateway = GatewayRevenueCat.instance;
  Map<String, String> _precos = {};
  String? _message;
  int _crystals = 0;
  bool _busy = false, _loading = true;
  late final _conta = ServicoArmazenamento.contaAtual;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final balance = await ServicoArmazenamento.carregarDados();
      final prices = await _gateway.produtosMoedas();
      if (mounted && ServicoArmazenamento.contaAtual == _conta) {
        setState(() {
          _precos = prices;
          _crystals = (balance['crystals'] as num? ?? 0).toInt();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _message = 'Não foi possível consultar a loja. Tente novamente.',
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _comprar(PacoteMoedas pacote) async {
    if (_busy || ServicoArmazenamento.contaAtual != _conta) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final result = await _gateway.comprarMoedas(pacote.id);
      if (!mounted) return;
      if (result == ResultadoCompra.cancelada) return;
      setState(
        () => _message = result == ResultadoCompra.pendente
            ? 'Pagamento pendente na loja. Os cristais serão creditados após a aprovação.'
            : 'Compra registrada. Aguarde a confirmação dos cristais no saldo; não é necessário comprar novamente.',
      );
      await ServicoArmazenamento.sincronizar();
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'A compra não foi concluída. Confira sua conta na loja e tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _abrir(Widget tela) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => tela),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Loja Strider')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 36),
      children: [
        Text(
          '💎 $_crystals cristais',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const Text(
          'SEU PRÓXIMO\nNÍVEL COMEÇA AQUI.',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Corra, conquiste e personalize. Cada quilômetro completo rende 50 moedas de Honra. Cristais são exclusivos para cosméticos.',
          style: TextStyle(color: Colors.white70, height: 1.5),
        ),
        const SizedBox(height: 22),
        PremiumCard(
          accent: StriderUI.amber,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.auto_awesome, color: StriderUI.amber),
              const SizedBox(height: 12),
              const Text(
                'SUA IDENTIDADE NA PISTA',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              const Text(
                'Molduras básicas, especiais e raras. Experimente no seu perfil antes de adquirir.',
                style: TextStyle(color: Colors.white70),
              ),
              TextButton(
                onPressed: _busy ? null : () => _abrir(const TelaMolduras()),
                child: const Text('EXPLORAR MOLDURAS →'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _abrir(const TelaPlanos()),
          icon: const Icon(Icons.workspace_premium_outlined),
          label: const Text('PRO · ELITE · LEGEND'),
        ),
        const SizedBox(height: 28),
        const Text(
          'PACOTES DE CRISTAIS',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2),
        ),
        const SizedBox(height: 12),
        if (_loading) const LinearProgressIndicator(),
        for (final pacote in PacoteMoedas.catalogo)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PremiumCard(
              accent: StriderUI.amber,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.toll, color: StriderUI.amber),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          pacote.nome,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${pacote.moedas} CRISTAIS',
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed:
                          _busy ||
                              !_precos.containsKey(pacote.id) ||
                              _conta == 'visitante'
                          ? null
                          : () => _comprar(pacote),
                      child: Text(_precos[pacote.id] ?? 'EM BREVE'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              _message!,
              style: const TextStyle(color: StriderUI.amber),
            ),
          ),
        if (_busy) const Center(child: CircularProgressIndicator()),
        if (!_loading && _precos.isEmpty)
          const Text(
            'Os pacotes aparecerão para compra após a configuração e validação das lojas. Preços confirmados na tela de pagamento.',
            style: TextStyle(color: Colors.white60, fontSize: 12),
          ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: _busy ? null : _load,
          child: const Text('ATUALIZAR LOJA'),
        ),
        const Text(
          'Moedas virtuais para uso exclusivo no Strider. Sem saque ou conversão em dinheiro.',
          style: TextStyle(color: Colors.white54, fontSize: 11),
        ),
      ],
    ),
  );
}
