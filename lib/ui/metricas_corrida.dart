import 'package:strider/l10n/texto_strider.dart';
import 'strider_ui.dart';
import 'package:flutter/material.dart';

class MetricasCorrida extends StatelessWidget {
  const MetricasCorrida({
    super.key,
    required this.distancia,
    required this.tempo,
    required this.ritmo,
    required this.kcal,
  });
  final String distancia, tempo, ritmo, kcal;
  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: StriderUI.cardGradient,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: StriderUI.divider),
    ),
    child: LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= 220 ? 2 : 1;
        final width = (box.maxWidth - (columns - 1) * 16) / columns;
        return Wrap(
          spacing: 16,
          runSpacing: 20,
          children: [
            SizedBox(
              width: width,
              child: _Metrica('Distância', distancia, 'km'),
            ),
            SizedBox(width: width, child: _Metrica('Tempo', tempo, '')),
            SizedBox(width: width, child: _Metrica('Ritmo', ritmo, '')),
            SizedBox(
              width: width,
              child: Tooltip(
                message:
                    'Estimativa MET pelo peso, faixa etária, tempo ativo e ritmo médio. Pausas não acumulam kcal. Sem dados físicos válidos, não há estimativa.',
                child: Column(
                  children: [
                    _Metrica('KCAL QUEIMADAS', kcal, 'kcal'),
                    const SizedBox(height: 2),
                    const TextoStrider(
                      'Estimativa',
                      style: TextStyle(color: Colors.white54, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _Metrica extends StatelessWidget {
  const _Metrica(this.titulo, this.valor, this.unidade);
  final String titulo, valor, unidade;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        mensagemStrider(context, titulo).toUpperCase(),
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 4),
      FittedBox(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              valor,
              style: StriderUI.metricaCorrida.copyWith(color: Colors.white),
            ),
            if (unidade.isNotEmpty) ...[
              const SizedBox(width: 2),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  unidade,
                  style: const TextStyle(
                    color: Color(0xFFFFFFFF),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ],
  );
}
