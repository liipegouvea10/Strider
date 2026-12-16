import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/texto_strider.dart';
import 'cores_strider.dart';
import 'feedback_strider.dart';
import 'strider_ui.dart';

class BarraComparativaDuelo extends StatelessWidget {
  const BarraComparativaDuelo({
    super.key,
    required this.distanciaEsquerda,
    required this.distanciaDireita,
    required this.nomeEsquerda,
    required this.nomeDireita,
    required this.participante,
  });

  final num distanciaEsquerda, distanciaDireita;
  final String nomeEsquerda, nomeDireita;
  final bool participante;

  static const _vermelho = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFF8585), Color(0xFFE05359), Color(0xFFB83340)],
  );
  static const _neutro = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF555555), Color(0xFF353535)],
  );

  double _distanciaValida(num valor) =>
      valor.isFinite && valor > 0 ? valor.toDouble() : 0;

  @override
  Widget build(BuildContext context) {
    final esquerda = _distanciaValida(distanciaEsquerda);
    final direita = _distanciaValida(distanciaDireita);
    final total = esquerda + direita;
    final formato = NumberFormat.decimalPatternDigits(
      locale: IdiomaInterface.de(context).toString(),
      decimalDigits: 2,
    );
    final diferenca = formato.format((esquerda - direita).abs());
    final empate = formato.format(0) == diferenca;
    final proporcao = empate ? .5 : esquerda / total;
    final mensagem = mensagemStrider(
      context,
      total == 0
          ? 'Aguardando a primeira corrida'
          : empate
          ? 'Duelo empatado'
          : !participante
          ? '{nome} lidera por {km} km'
          : esquerda > direita
          ? 'Você lidera por {km} km'
          : 'Você está {km} km atrás',
      {
        'nome': esquerda > direita ? nomeEsquerda : nomeDireita,
        'km': diferenca,
      },
    );
    final cor = empate
        ? Colors.white70
        : esquerda > direita || !participante
        ? verdeStrider
        : const Color(0xFFFF8585);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label:
              '$nomeEsquerda: ${formato.format(esquerda)} km. '
              '$nomeDireita: ${formato.format(direita)} km.',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: ColoredBox(
              color: StriderUI.surface,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: .5, end: proporcao),
                duration: reduzirAnimacoes(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                builder: (context, divisao, _) => SizedBox(
                  height: 16,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: divisao,
                        child: DecoratedBox(
                          key: const ValueKey('barra-duelo-esquerda'),
                          decoration: BoxDecoration(
                            gradient: empate
                                ? _neutro
                                : esquerda > direita
                                ? gradienteVerde
                                : _vermelho,
                          ),
                        ),
                      ),
                      FractionallySizedBox(
                        alignment: Alignment.centerRight,
                        widthFactor: 1 - divisao,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: empate
                                ? _neutro
                                : direita > esquerda
                                ? gradienteVerde
                                : _vermelho,
                          ),
                        ),
                      ),
                      if (divisao > 0 && divisao < 1)
                        Align(
                          alignment: Alignment(divisao * 2 - 1, 0),
                          child: const SizedBox(
                            width: 2,
                            height: 16,
                            child: ColoredBox(color: Color(0xB3000000)),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          mensagem,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: cor,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
