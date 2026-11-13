import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';
import '../servico_assinatura.dart';
import '../servico_competicao.dart';
import '../telas/tela_privacidade.dart';
import '../ui/moldura_premium.dart';
import '../ui/strider_ui.dart';

class TelaPlanos extends StatefulWidget {
  const TelaPlanos({super.key, this.gateway, this.service});
  final GatewayAssinatura? gateway;
  final ServicoCompeticao? service;
  @override
  State<TelaPlanos> createState() => _TelaPlanosState();
}

class _TelaPlanosState extends State<TelaPlanos> with WidgetsBindingObserver {
  late final _gateway = widget.gateway ?? GatewayRevenueCat.instance;
  late final _service = widget.service ?? ServicoCompeticao();
  PlanoStrider _plan = const PlanoStrider();
  List<ProdutoAssinatura> _produtos = [];
  bool _busy = false, _loading = true;
  String? _message;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) _load();
  }

  Future<void> _load() async {
    try {
      final plan = await _service.plano();
      if (mounted) setState(() => _plan = plan);
    } catch (_) {
      /* Nunca concede PRO a partir do cache de compras. */
    }
    try {
      final products = await _gateway.produtos();
      if (mounted) setState(() => _produtos = products);
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Não foi possível consultar os planos na loja. Tente novamente.',
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _acao(Future<void> Function() action, String message) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
      if (!mounted) return;
      setState(() => _message = message);
      await _load();
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Não foi possível concluir. Verifique sua conta na loja e tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkout(String id) async {
    if (_busy) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            TelaCheckout(plan: id, gateway: _gateway, service: _service),
      ),
    );
    if (mounted) await _load();
  }

  Widget _card(String id, double width) {
    final matching = _produtos.where((p) => p.plano == id);
    final product = matching.isEmpty ? null : matching.first;
    final color = id == 'pro1'
        ? const Color(0xFFA5CEEF)
        : id == 'pro2'
        ? StriderUI.amber
        : const Color(0xFFFF684A);
    final benefits = id == 'pro1'
        ? [
            '1.000 cristais por mês',
            'Cristais para itens cosméticos',
            'Até 3 duelos simultâneos',
            'Moldura exclusiva PRO',
          ]
        : id == 'pro2'
        ? [
            '3.000 cristais por mês',
            'Cristais para itens cosméticos',
            'Até 6 duelos simultâneos',
            'Moldura exclusiva ELITE',
          ]
        : [
            'Todas as molduras da loja enquanto ativo',
            '6.000 cristais na assinatura e por mês',
            'Cristais para itens cosméticos',
            'Moldura exclusiva LEGEND',
            'Até 6 duelos simultâneos',
          ];
    return SizedBox(
      width: width,
      child: PremiumCard(
        accent: color,
        gradientColors: id == 'pro1'
            ? const [Color(0xFF34475B), Color(0xFF1A222D), Color(0xFF10151B)]
            : id == 'pro2'
            ? const [Color(0xFF49371C), Color(0xFF211C15), Color(0xFF14120F)]
            : const [Color(0xFF23151B), Color(0xFF0E0E10), Color(0xFF171112)],
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: MolduraPremium(
                radius: 30,
                id: id == 'pro1'
                    ? 'PRO1'
                    : id == 'pro2'
                    ? 'PRO2'
                    : 'PRO3',
                child: const ColoredBox(
                  color: StriderUI.bg,
                  child: Center(
                    child: Icon(
                      Icons.directions_run,
                      size: 32,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              id == 'pro1'
                  ? 'PRO'
                  : id == 'pro2'
                  ? 'ELITE'
                  : 'LEGEND',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 23,
                color: color,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              product?.preco ?? (_loading ? 'Consultando…' : 'Indisponível'),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 22),
            ),
            const Text(
              '/mês · assinatura na loja',
              style: TextStyle(color: Colors.white54, fontSize: 11),
            ),
            const SizedBox(height: 18),
            ...benefits.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_circle_outline, size: 14, color: color),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        s,
                        style: const TextStyle(fontSize: 12, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy || _plan.pro || product == null
                    ? null
                    : () => _checkout(id),
                child: Text(
                  _plan.id == id ? 'SEU PLANO' : 'ASSINAR',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend(double width) {
    final card = _card('pro3', width);
    if (MediaQuery.disableAnimationsOf(context)) return card;
    return card.animate().shimmer(
      duration: const Duration(seconds: 4),
      color: const Color(0x18FF7A51),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Planos Strider')),
    body: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const Text(
          'SEU PRÓXIMO\nNÍVEL COMEÇA AQUI.',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 30,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Plano atual: ${_plan.nome}',
          style: const TextStyle(color: StriderUI.amber),
        ),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, box) {
            final cols =
                box.maxWidth >= 300 &&
                    MediaQuery.textScalerOf(context).scale(12) < 17
                ? 2
                : 1;
            final width = (box.maxWidth - (cols - 1) * 12) / cols;
            return Wrap(
              spacing: 12,
              runSpacing: 16,
              children: [
                _card('pro1', width),
                _card('pro2', width),
                _legend(box.maxWidth),
              ],
            );
          },
        ),
        if (!_loading && _produtos.isEmpty) ...[
          const SizedBox(height: 18),
          const PremiumCard(
            child: Text(
              'As assinaturas ainda não estão disponíveis nesta versão. Os produtos e preços serão exibidos após a configuração das lojas.',
            ),
          ),
        ],
        const SizedBox(height: 24),
        const PremiumCard(
          child: Text(
            'BÁSICO · GRATUITO\nRecompensas padrão, 1 duelo simultâneo e seu inventário atual preservado.',
          ),
        ),
        const SizedBox(height: 16),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _message!,
              style: const TextStyle(color: StriderUI.amber),
            ),
          ),
        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () => _acao(
                  () async {
                    await _gateway.restaurar();
                    await _gateway.atualizar();
                  },
                  'Restauração enviada. Os benefícios aparecem após a confirmação do servidor.',
                ),
          icon: const Icon(Icons.restore),
          label: const Text('RESTAURAR COMPRAS'),
        ),
        TextButton(
          onPressed: _busy
              ? null
              : () =>
                    _acao(_gateway.atualizar, 'Status consultado no servidor.'),
          child: const Text('ATUALIZAR STATUS DO PLANO'),
        ),
        TextButton(
          onPressed: _busy
              ? null
              : () => _acao(
                  _gateway.gerenciar,
                  'Gerencie a renovação na loja em que assinou.',
                ),
          child: const Text('GERENCIAR ASSINATURA NA LOJA'),
        ),
        if (_busy) const Center(child: CircularProgressIndicator()),
        const SizedBox(height: 12),
        const _CondicoesAssinatura(),
        const SizedBox(height: 24),
      ],
    ),
  );
}

class TelaCheckout extends StatefulWidget {
  const TelaCheckout({
    super.key,
    required this.plan,
    this.gateway,
    this.service,
  });
  final String plan;
  final GatewayAssinatura? gateway;
  final ServicoCompeticao? service;
  @override
  State<TelaCheckout> createState() => _TelaCheckoutState();
}

class _TelaCheckoutState extends State<TelaCheckout> {
  late final _gateway = widget.gateway ?? GatewayRevenueCat.instance;
  ProdutoAssinatura? _product;
  bool _busy = false;
  String? _message;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final products = await _gateway.produtos();
      final matching = products.where((p) => p.plano == widget.plan);
      if (mounted) {
        setState(() => _product = matching.isEmpty ? null : matching.first);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Não foi possível consultar a loja.');
      }
    }
  }

  Future<void> _comprar() async {
    if (_busy || _product == null) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final result = await _gateway.comprar(widget.plan);
      if (!mounted) return;
      if (result == ResultadoCompra.cancelada) return;
      if (result == ResultadoCompra.pendente) {
        setState(
          () => _message =
              'Pagamento pendente de aprovação na loja. Você será atualizado após a confirmação.',
        );
        return;
      }
      setState(
        () => _message =
            'Compra registrada na loja. Confirmando benefícios no servidor…',
      );
      try {
        await _gateway.atualizar();
        final confirmed = await (widget.service ?? ServicoCompeticao()).plano();
        if (mounted) {
          setState(
            () => _message = confirmed.pro
                ? 'Plano confirmado: ${confirmed.nome}.'
                : 'A loja registrou sua compra. Aguardando confirmação dos benefícios; use Atualizar status em Planos.',
          );
        }
      } catch (_) {
        if (mounted) {
          setState(
            () => _message =
                'Compra registrada na loja. Os benefícios serão atualizados quando o servidor confirmar. Não é necessário comprar novamente.',
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'A loja não conseguiu concluir a compra. Verifique sua conexão e tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Assinatura na loja')),
    body: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Text(
          widget.plan == 'pro3'
              ? 'STRIDER LEGEND'
              : widget.plan == 'pro2'
              ? 'STRIDER ELITE'
              : 'STRIDER PRO',
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 28),
        ),
        const SizedBox(height: 16),
        Text(
          _product == null ? 'Preço indisponível' : '${_product!.preco}/mês',
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 30,
            color: StriderUI.amber,
          ),
        ),
        const SizedBox(height: 24),
        const PremiumCard(
          child: Text(
            'A confirmação e o pagamento acontecem no Google Play ou na App Store. As formas de pagamento disponíveis são definidas pela sua loja.',
          ),
        ),
        const SizedBox(height: 24),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              _message!,
              style: const TextStyle(color: StriderUI.amber),
            ),
          ),
        FilledButton(
          onPressed: _busy || _product == null ? null : _comprar,
          child: Text(_busy ? 'CONFIRMANDO…' : 'ASSINAR PELA LOJA'),
        ),
        const SizedBox(height: 24),
        const _CondicoesAssinatura(),
      ],
    ),
  );
}

class _CondicoesAssinatura extends StatelessWidget {
  const _CondicoesAssinatura();
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Assinatura mensal com renovação automática, salvo cancelamento nas configurações da loja. O preço e as condições finais são apresentados pela loja antes da confirmação. A exclusão da conta Strider não cancela a assinatura na loja. Benefícios dependem da confirmação do servidor.',
        style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.5),
      ),
      TextButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const TelaPrivacidade()),
        ),
        child: const Text('Política de Privacidade'),
      ),
      TextButton(
        onPressed: () async {
          await launchUrl(
            Uri.parse(
              'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/',
            ),
            mode: LaunchMode.externalApplication,
          );
        },
        child: const Text('Termos padrão da App Store (EULA)'),
      ),
    ],
  );
}
