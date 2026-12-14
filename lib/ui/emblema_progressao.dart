import 'package:flutter/material.dart';
import 'strider_ui.dart';

import '../modelos/progressao_corrida.dart';

class EmblemaProgressao extends StatelessWidget {
  EmblemaProgressao.patente(
    PatenteCorrida patente, {
    super.key,
    required this.tamanho,
    this.bloqueado = false,
  }) : arquivo = patente.name,
       icone = Icons.shield_outlined;

  const EmblemaProgressao.prestigio(
    int nivel, {
    super.key,
    required this.tamanho,
    this.bloqueado = false,
  }) : arquivo = 'prestigio_$nivel',
       icone = Icons.star_rounded;

  final String arquivo;
  final double tamanho;
  final bool bloqueado;
  final IconData icone;

  @override
  Widget build(BuildContext context) {
    final imagem = Image.asset(
      'assets/progressao/$arquivo.png',
      fit: BoxFit.contain,
      cacheWidth: (tamanho * MediaQuery.devicePixelRatioOf(context)).ceil(),
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) =>
          Icon(icone, size: tamanho, color: Colors.white70),
    );
    return SizedBox.square(
      dimension: tamanho,
      child: bloqueado
          ? Stack(
              fit: StackFit.expand,
              children: [
                ColorFiltered(
                  colorFilter: const ColorFilter.matrix([
                    .09,
                    .17,
                    .04,
                    0,
                    4,
                    .09,
                    .17,
                    .04,
                    0,
                    4,
                    .09,
                    .17,
                    .04,
                    0,
                    4,
                    0,
                    0,
                    0,
                    1,
                    0,
                  ]),
                  child: imagem,
                ),
                const Positioned(
                  right: 0,
                  bottom: 0,
                  child: Icon(
                    Icons.lock_outline,
                    size: 17,
                    color: Colors.white70,
                  ),
                ),
              ],
            )
          : imagem,
    );
  }
}

class SeloPrestigio3D extends StatelessWidget {
  const SeloPrestigio3D({
    super.key,
    required this.nivel,
    required this.tamanho,
  });

  final int nivel;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    final indice = nivel.clamp(1, ProgressaoCorrida.metais.length);
    return Semantics(
      label: 'Prestígio $indice · ${ProgressaoCorrida.metais[indice - 1]}',
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: StriderUI.surface,
          border: Border.all(color: StriderUI.divider),
        ),
        child: Padding(
          padding: EdgeInsets.all(tamanho * .08),
          child: EmblemaProgressao.prestigio(indice, tamanho: tamanho * .84),
        ),
      ),
    );
  }
}

class TextoPrestigioPerfil extends StatelessWidget {
  const TextoPrestigioPerfil({super.key, required this.nivel});

  final int nivel;

  @override
  Widget build(BuildContext context) {
    if (nivel < 1 || nivel > ProgressaoCorrida.metais.length) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Text(
        'Prestígio $nivel · ${ProgressaoCorrida.metais[nivel - 1]}',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}
