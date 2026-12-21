import '../ui/cores_strider.dart';
import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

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
  SituacaoAssinatura? _situacao;
  int _consulta = 0;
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
    final consulta = ++_consulta;
    try {
      final plan = await _service.plano();
      if (!mounted || consulta != _consulta) return;
      setState(() {
        _plan = plan;
        _planoConsultado = true;
        _situacao = null;
      });
    } catch (_) {
      // O servidor continua sendo a fonte do plano ativo.
    }
    try {
      final products = await _gateway.produtos();
      if (!mounted || consulta != _consulta) return;
      setState(() => _produtos = products);
    } catch (_) {
      if (!mounted || consulta != _consulta) return;
      setState(
        () => _message =
            'Não foi possível consultar os planos na loja. Tente novamente.',
      );
    }
    if (_plan.pro) {
      try {
        final situacao = await _gateway.situacao(_plan.id);
        if (mounted && consulta == _consulta) {
          setState(() => _situacao = situacao);
        }
      } catch (_) {
        // O acesso confirmado permanece visível se a loja não responder.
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

  Future<void> _checkout(String id, {bool upgrade = false}) async {
    if (_busy) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => TelaCheckout(
          plan: id,
          gateway: _gateway,
          service: _service,
          upgrade: upgrade,
        ),
      ),
    );
    if (mounted) await _load();
  }

  Widget _card(String id, {bool alinharAcao = false}) {
    final matching = _produtos.where((p) => p.plano == id);
    final product = matching.isEmpty ? null : matching.first;
    final temPlanilhas = id == 'pro2';
    final atual = _plan.id == id;
    final upgrade =
        _plan.id == 'pro1' &&
        id == 'pro2' &&
        _situacao?.podeMudarParaPro2 == true;
    final renovacaoDesativada = atual && _situacao?.renovacaoDesativada == true;
    final venceEm = renovacaoDesativada ? _situacao?.venceEm : null;
    final rotuloAtivo = venceEm == null
        ? mensagemStrider(context, 'Plano ativo')
        : mensagemStrider(context, 'Ativo até {date}', {
            'date': DateFormat('dd/MM/yyyy').format(venceEm.toLocal()),
          });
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
        accent: atual || temPlanilhas ? verdeStrider : StriderUI.divider,
        borderColor: atual ? verdeStrider : null,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  temPlanilhas
                      ? Icons.calendar_month_outlined
                      : Icons.bolt_rounded,
                  color: verdeStrider,
                  size: 23,
                ),
                const SizedBox(width: 9),
                Text(
                  temPlanilhas ? 'Pro 2' : 'Pro 1',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
            ),
            if (atual) ...[
              const SizedBox(height: 10),
              BadgeRelevo(
                color: verdeStrider,
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    const Icon(
                      Icons.check_circle,
                      size: 16,
                      color: verdeStrider,
                    ),
                    Text(
                      rotuloAtivo,
                      style: const TextStyle(
                        color: verdeStrider,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (renovacaoDesativada)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: TextoStrider(
                    'Renovação desativada',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
            ],
            const SizedBox(height: 12),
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
            const SizedBox(height: 16),
            ...benefits.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      size: 18,
                      color: verdeStrider,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: TextoStrider(
                        s,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          fontWeight: temPlanilhas && s.startsWith('Planilhas')
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (alinharAcao) const Spacer(),
            if (!_plan.pro || upgrade) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: verdeStrider,
                    foregroundColor: StriderUI.bg,
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: StriderUI.font,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: _busy
                      ? null
                      : () => _checkout(id, upgrade: upgrade),
                  child: TextoStrider(
                    upgrade ? 'Mudar para PRO 2' : 'Assinar',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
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
          builder: (context, caixa) {
            final larguraMinima = MediaQuery.textScalerOf(context).scale(390);
            if (caixa.maxWidth < larguraMinima) {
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
                  Expanded(child: _card('pro1', alinharAcao: true)),
                  const SizedBox(width: 12),
                  Expanded(child: _card('pro2', alinharAcao: true)),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 18),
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
        const SizedBox(height: 16),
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
    this.upgrade = false,
  });
  final String plan;
  final bool upgrade;
  final GatewayAssinatura? gateway;
  final ServicoCompeticao? service;
  @override
  State<TelaCheckout> createState() => _TelaCheckoutState();
}

class _TelaCheckoutState extends State<TelaCheckout> {
  late final _gateway = widget.gateway ?? GatewayRevenueCat.instance;
  ProdutoAssinatura? _product;
  bool _busy = false;
  bool _aguardandoCompra = false;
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
    if (_busy || _aguardandoCompra) return;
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
      final result = await _gateway.comprar(
        widget.plan,
        upgrade: widget.upgrade,
      );
      if (!mounted) return;
      if (result == ResultadoCompra.cancelada) return;
      if (widget.upgrade) setState(() => _aguardandoCompra = true);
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
            () => _message = confirmed.id == widget.plan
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
    appBar: AppBar(
      title: TextoStrider(
        widget.upgrade ? 'Mudar para PRO 2' : 'Assinatura na loja',
      ),
    ),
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
        PremiumCard(
          child: TextoStrider(
            widget.upgrade
                ? 'A Google Play mostra a diferença proporcional antes de confirmar. O PRO 2 substitui o PRO 1 para o restante do período.'
                : 'A confirmação e o pagamento acontecem no Google Play ou na App Store. As formas de pagamento disponíveis são definidas pela sua loja.',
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
          onPressed: _busy || _aguardandoCompra ? null : _comprar,
          child: TextoStrider(
            _busy
                ? 'CONFIRMANDO…'
                : widget.upgrade
                ? 'MUDAR PELA GOOGLE PLAY'
                : 'ASSINAR PELA LOJA',
          ),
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
