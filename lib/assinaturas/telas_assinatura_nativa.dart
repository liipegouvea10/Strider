import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';

import 'package:url_launcher/url_launcher.dart';
import '../servico_assinatura.dart';
import '../servico_competicao.dart';
import '../telas/tela_privacidade.dart';
import '../ui/strider_ui.dart';

String precoReferencia(String plano) => switch (plano) {
  'pro1' => 'R\$ 9,90',
  'pro2' => 'R\$ 19,90',
  _ => 'R\$ 59,90',
};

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
  bool _busy = false;
  bool _planoConsultado = false;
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
      if (mounted) {
        setState(() {
          _plan = plan;
          _planoConsultado = true;
        });
      }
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

  Widget _card(String id, {bool alinharBotao = false}) {
    final matching = _produtos.where((p) => p.plano == id);
    final product = matching.isEmpty ? null : matching.first;
    final color = id == 'pro1'
        ? const Color(0xFFC9C9C9)
        : id == 'pro2'
        ? StriderUI.emphasis
        : const Color(0xFF898989);
    final benefits = [
      id == 'pro1'
          ? '3 duelos aceitos por semana'
          : '5 duelos aceitos por semana',
      'Liga PRO enquanto a assinatura estiver ativa',
      'Molduras exclusivas com acesso permanente',
      if (id == 'pro2') 'Planilhas Strider com acesso permanente',
    ];
    return SizedBox(
      width: double.infinity,
      child: PremiumCard(
        accent: color,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.directions_run, color: color, size: 26),
            const SizedBox(height: 8),
            Text(
              id == 'pro1'
                  ? 'Pro 1'
                  : id == 'pro2'
                  ? 'Pro 2'
                  : 'Pro 3',
              style: TextStyle(
                fontFamily: StriderUI.font,
                fontFeatures: const [FontFeature.tabularFigures()],
                fontWeight: FontWeight.w700,
                fontSize: 23,
                color: color,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              product?.preco ?? precoReferencia(id),
              style: const TextStyle(
                fontFamily: StriderUI.font,
                fontFeatures: [FontFeature.tabularFigures()],
                fontWeight: FontWeight.w700,
                fontSize: 22,
              ),
            ),
            Text(
              product == null
                  ? '/mês · preço de referência'
                  : '/mês · assinatura na loja',
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
            const SizedBox(height: 10),
            ...benefits.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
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
            if (alinharBotao) const Spacer(),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy
                    ? null
                    : () => _plan.pro
                          ? _acao(
                              _gateway.gerenciar,
                              'Consulte sua assinatura na loja.',
                            )
                          : _checkout(id),
                child: Text(
                  _plan.id == id
                      ? 'PLANO ATUAL'
                      : _plan.pro
                      ? 'GERENCIAR'
                      : 'ASSINAR',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const TextoStrider('Planos Strider')),
    body: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const TextoStrider(
          'SEU PRÓXIMO\nNÍVEL COMEÇA AQUI.',
          style: TextStyle(
            fontFamily: StriderUI.font,
            fontFeatures: [FontFeature.tabularFigures()],
            fontWeight: FontWeight.w700,
            fontSize: 30,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 12),
        BadgeRelevo(
          color: StriderUI.emphasis,
          child: Text(
            _planoConsultado
                ? 'Plano ${_plan.nome} (Atual)'
                : 'Consultando plano atual…',
            style: const TextStyle(color: StriderUI.emphasis),
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, box) {
            final ladoALado =
                box.maxWidth >= 300 &&
                MediaQuery.textScalerOf(context).scale(12) < 17;
            if (!ladoALado) {
              return Column(
                children: [
                  _card('pro1'),
                  const SizedBox(height: 16),
                  _card('pro2'),
                ],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _card('pro1', alinharBotao: true)),
                  const SizedBox(width: 12),
                  Expanded(child: _card('pro2', alinharBotao: true)),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        const TextoStrider(
          'A cota de duelos renova toda segunda-feira, à meia-noite de Brasília. Duelos não usados não acumulam.',
        ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              _message!,
              style: const TextStyle(color: StriderUI.emphasis),
            ),
          ),
        PremiumCard(
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            title: const TextoStrider(
              'Gerenciar assinatura e termos',
              style: TextStyle(fontSize: 13),
            ),
            childrenPadding: const EdgeInsets.all(12),
            children: [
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
                label: const TextoStrider('RESTAURAR COMPRAS'),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _acao(
                        _gateway.atualizar,
                        'Status consultado no servidor.',
                      ),
                child: const TextoStrider('ATUALIZAR STATUS DO PLANO'),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _acao(
                        _gateway.gerenciar,
                        'Gerencie a renovação na loja em que assinou.',
                      ),
                child: const TextoStrider('GERENCIAR ASSINATURA NA LOJA'),
              ),
              if (_busy) const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 12),
              const _CondicoesAssinatura(),
            ],
          ),
        ),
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
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (_product == null) {
        await _load();
        if (!mounted) return;
        if (_product == null) {
          setState(
            () => _message =
                'A loja ainda não disponibilizou este plano para sua conta. O valor exibido é uma referência. Tente novamente em instantes.',
          );
          return;
        }
      }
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
    appBar: AppBar(title: const TextoStrider('Assinatura na loja')),
    body: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Text(
          widget.plan == 'pro3'
              ? 'STRIDER PRO 3'
              : widget.plan == 'pro2'
              ? 'STRIDER PRO 2'
              : 'STRIDER PRO 1',
          style: const TextStyle(
            fontFamily: StriderUI.font,
            fontFeatures: [FontFeature.tabularFigures()],
            fontWeight: FontWeight.w700,
            fontSize: 28,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '${_product?.preco ?? precoReferencia(widget.plan)}/mês',
          style: const TextStyle(
            fontFamily: StriderUI.font,
            fontFeatures: [FontFeature.tabularFigures()],
            fontWeight: FontWeight.w700,
            fontSize: 30,
            color: StriderUI.emphasis,
          ),
        ),
        if (_product == null)
          const TextoStrider(
            'Preço de referência. O preço final será confirmado pela loja.',
            style: TextStyle(fontSize: 12, color: Colors.white60),
          ),
        const SizedBox(height: 24),
        const PremiumCard(
          child: TextoStrider(
            'A confirmação e o pagamento acontecem no Google Play ou na App Store. As formas de pagamento disponíveis são definidas pela sua loja.',
          ),
        ),
        const SizedBox(height: 24),
        const SizedBox(height: 12),
        const TextoStrider(
          'A cota de duelos renova toda segunda-feira, à meia-noite de Brasília. Duelos não usados não acumulam.',
        ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              _message!,
              style: const TextStyle(color: StriderUI.emphasis),
            ),
          ),
        FilledButton(
          onPressed: _busy ? null : _comprar,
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
      const TextoStrider(
        'Assinatura mensal com renovação automática, salvo cancelamento nas configurações da loja. O preço e as condições finais são apresentados pela loja antes da confirmação. A exclusão da conta Strider não cancela a assinatura na loja. A cota de duelos e o acesso à Liga PRO duram até o fim do período pago. As molduras e as planilhas desbloqueadas permanecem na conta após o cancelamento. Os benefícios dependem da confirmação do servidor.',
        style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.5),
      ),
      TextButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const TelaPrivacidade()),
        ),
        child: const TextoStrider('Política de Privacidade'),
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
        child: const TextoStrider('Termos padrão da App Store (EULA)'),
      ),
    ],
  );
}
