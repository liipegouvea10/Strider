import 'package:flutter/material.dart';
import 'cores_strider.dart';

/// Same undistorted emblem and wordmark in the app bar and animated splash.
class LogotipoStrider extends StatelessWidget {
  const LogotipoStrider({
    super.key,
    this.size = 30,
    this.fontSize = 17,
    this.vertical = false,
  });
  final double size, fontSize;
  final bool vertical;
  @override
  Widget build(BuildContext context) {
    final word = Text(
      'STRIDER',
      style: TextStyle(
        fontFamily: 'BarlowCondensed',
        fontWeight: FontWeight.w800,
        fontSize: fontSize,
        letterSpacing: 2,
        color: Colors.white,
      ),
    );
    return vertical
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EmblemaBoasVindas(size: size),
              const SizedBox(height: 14),
              word,
            ],
          )
        : Row(
            children: [
              EmblemaBoasVindas(size: size),
              const SizedBox(width: 12),
              Flexible(
                child: FittedBox(fit: BoxFit.scaleDown, child: word),
              ),
            ],
          );
  }
}

class EmblemaBoasVindas extends StatelessWidget {
  const EmblemaBoasVindas({super.key, this.size = 104});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/brand/strider-runner.png',
    color: verdeStrider,
    colorBlendMode: BlendMode.modulate,
    width: size,
    height: size,
    fit: BoxFit.contain,
    semanticLabel: 'Logotipo Strider',
  );
}
