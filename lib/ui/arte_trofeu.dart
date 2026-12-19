import 'package:flutter/material.dart';

import 'cores_strider.dart';
import 'feedback_strider.dart';
import 'strider_ui.dart';
import 'trofeu_premium.dart';

class ArteTrofeu extends StatelessWidget {
  const ArteTrofeu({
    super.key,
    required this.id,
    required this.altura,
    required this.conquistado,
    this.corAlternativa = const Color(0xFFE4E4E4),
    this.celebrar = false,
  });

  final String? id;
  final double altura;
  final bool conquistado, celebrar;
  final Color corAlternativa;

  Color get _luz => switch (id) {
    'c1' || 'du1' || 'du3' || 'rpg_night' => const Color(0xFFB5A0FF),
    'c2' ||
    'c5' ||
    'd5' ||
    'd10' ||
    'd11' ||
    'du7' ||
    'rpg_sunrise' => const Color(0xFFFFD893),
    _ => const Color(0xFFD6E7FF),
  };

  Widget _iluminar(BuildContext context, Widget imagem) {
    if (!celebrar || reduzirAnimacoes(context)) return imagem;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 740),
      curve: Curves.easeInOutCubic,
      child: imagem,
      builder: (context, fase, child) {
        if (fase == 1) return child!;
        final centro = -1.65 + fase * 3.3;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(centro - .48, -.70),
            end: Alignment(centro + .48, .70),
            colors: [
              Colors.transparent,
              _luz.withValues(alpha: .59),
              Colors.transparent,
            ],
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final alternativa = TrofeuPremium(
      unlocked: true,
      color: corAlternativa,
      size: altura,
    );
    final imagem = id == null
        ? alternativa
        : Image.asset(
            'assets/trofeus/$id.png',
            fit: BoxFit.contain,
            cacheWidth: (altura * MediaQuery.devicePixelRatioOf(context))
                .ceil(),
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => alternativa,
          );
    return SizedBox(
      height: altura,
      width: altura * 1.16,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (conquistado) ...[
            Align(
              alignment: const Alignment(0, -.15),
              child: FractionallySizedBox(
                widthFactor: 1,
                heightFactor: .98,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      radius: .61,
                      colors: [
                        _luz.withValues(alpha: .28),
                        _luz.withValues(alpha: .12),
                        Colors.transparent,
                      ],
                      stops: const [0, .46, 1],
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                widthFactor: .70,
                heightFactor: .18,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: [
                        verdeStrider.withValues(alpha: .38),
                        Colors.transparent,
                      ],
                      radius: .53,
                      transform: const _ReflexoHorizontal(),
                    ),
                  ),
                ),
              ),
            ),
            _iluminar(context, imagem),
            Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                widthFactor: .58,
                child: SizedBox(
                  height: altura >= 120 ? 2 : 1.25,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          verdeStrider.withValues(alpha: .70),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ] else
            ColorFiltered(
              colorFilter: const ColorFilter.matrix([
                .17,
                .29,
                .05,
                0,
                5,
                .17,
                .29,
                .05,
                0,
                7,
                .17,
                .29,
                .05,
                0,
                8,
                0,
                0,
                0,
                1,
                0,
              ]),
              child: imagem,
            ),
          if (!conquistado)
            Align(
              alignment: Alignment.bottomRight,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: StriderUI.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: StriderUI.outlineSuave, width: .65),
                ),
                child: Icon(
                  Icons.lock_outline,
                  color: Colors.white70,
                  size: altura >= 120 ? 21 : 13,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReflexoHorizontal extends GradientTransform {
  const _ReflexoHorizontal();

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.diagonal3Values(bounds.width / bounds.height, 1, 1)
      ..setTranslationRaw(
        bounds.center.dx * (1 - bounds.width / bounds.height),
        0,
        0,
      );
  }
}
