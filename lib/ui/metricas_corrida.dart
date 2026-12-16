import 'package:strider/l10n/texto_strider.dart';
import 'strider_ui.dart';
import 'cores_strider.dart';
import 'package:flutter/material.dart';

class MetricasCorrida extends StatelessWidget {
  const MetricasCorrida({
    super.key,
    required this.distancia,
    required this.tempo,
    required this.ritmo,
    required this.kcal,
    this.ampliadas = false,
    this.onAlternar,
  });
  final String distancia, tempo, ritmo, kcal;
  final bool ampliadas;
  final VoidCallback? onAlternar;
  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,

    decoration: BoxDecoration(
      gradient: StriderUI.cardGradient,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: StriderUI.divider),
    ),
    child: Stack(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            onAlternar == null ? 16 : 34,
            16,
            16,
          ),
          child: _grade(),
        ),
        if (onAlternar != null)
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
              iconSize: 20,
              isSelected: ampliadas,
              tooltip: mensagemStrider(
                context,
                ampliadas ? 'Mostrar mapa' : 'Ampliar métricas',
              ),
              onPressed: onAlternar,
              icon: const Icon(Icons.fullscreen_rounded),
              selectedIcon: const Icon(Icons.fullscreen_exit_rounded),
              color: ampliadas ? verdeStrider : Colors.white,
            ),
          ),
      ],
    ),
  );

  Widget _grade() => LayoutBuilder(
    builder: (context, box) {
      final metricas = [
        _Metrica('Distância', distancia, 'km', ampliada: ampliadas),
        _Metrica('Tempo', tempo, '', ampliada: ampliadas),
        _Metrica('Ritmo', ritmo, '', ampliada: ampliadas),
        Tooltip(
          message:
              'Estimativa MET pelo peso, faixa etária, tempo ativo e ritmo médio. Pausas não acumulam kcal. Sem dados físicos válidos, não há estimativa.',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Metrica('KCAL QUEIMADAS', kcal, 'kcal', ampliada: ampliadas),
              const SizedBox(height: 2),
              TextoStrider(
                'Estimativa',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: ampliadas ? 12 : 10,
                ),
              ),
            ],
          ),
        ),
      ];
      if (ampliadas) {
        return Column(
          children: [
            for (var linha = 0; linha < 2; linha++) ...[
              if (linha > 0) const Divider(height: 1, color: StriderUI.divider),
              Expanded(
                child: Row(
                  children: [
                    for (var coluna = 0; coluna < 2; coluna++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: metricas[linha * 2 + coluna],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      }
      final columns = box.maxWidth >= 220 ? 2 : 1;
      final width = (box.maxWidth - (columns - 1) * 16) / columns;
      return Wrap(
        spacing: 16,
        runSpacing: 20,
        children: [
          for (final metrica in metricas)
            SizedBox(width: width, child: metrica),
        ],
      );
    },
  );
}

class _Metrica extends StatelessWidget {
  const _Metrica(
    this.titulo,
    this.valor,
    this.unidade, {
    required this.ampliada,
  });
  final String titulo, valor, unidade;
  final bool ampliada;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        mensagemStrider(context, titulo).toUpperCase(),
        textAlign: TextAlign.center,
        style: TextStyle(
          color: ampliada ? Colors.white70 : Colors.white54,
          fontSize: ampliada ? 13 : 11,
          fontWeight: FontWeight.bold,
        ),
      ),
      SizedBox(height: ampliada ? 8 : 4),
      FittedBox(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              valor,
              style: StriderUI.metricaCorrida.copyWith(
                color: Colors.white,
                fontSize: ampliada ? 50 : StriderUI.metricaCorrida.fontSize,
              ),
            ),
            if (unidade.isNotEmpty) ...[
              const SizedBox(width: 2),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  unidade,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: ampliada ? 16 : 12,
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
