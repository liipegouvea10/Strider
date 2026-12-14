import 'package:flutter/material.dart';
import '../servico_competicao.dart';
import 'strider_ui.dart';

class BannerPro extends StatefulWidget {
  const BannerPro({super.key, required this.plan, required this.onPressed});
  final PlanoStrider plan;
  final VoidCallback onPressed;
  @override
  State<BannerPro> createState() => _BannerProState();
}

class _BannerProState extends State<BannerPro>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            widget.plan.pro ? Icons.verified : Icons.bolt,
            color: StriderUI.emphasis,
            size: 28,
          ),
          const SizedBox(height: 12),
          Text(
            widget.plan.pro
                ? 'Você é um Atleta ${widget.plan.nome}'
                : 'Desbloqueie seu Potencial Máximo!',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            widget.plan.pro
                ? 'Seu plano está ativo. Cada treino leva você mais longe.'
                : 'Assine o Strider PRO. Multiplique suas moedas e domine a Arena.',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: widget.onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: StriderUI.emphasis,
              foregroundColor: Colors.black,
            ),
            child: Text(widget.plan.pro ? 'MEU PLANO' : 'Conhecer Planos'),
          ),
        ],
      ),
    ),
    builder: (context, child) => DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: StriderUI.outline),
        gradient: StriderUI.cardGradient,
      ),
      child: child,
    ),
  );
}
