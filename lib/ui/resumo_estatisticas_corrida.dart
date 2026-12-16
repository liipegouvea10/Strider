import 'package:flutter/material.dart';
import '../l10n/texto_strider.dart';
import 'card_corrida.dart';
import 'cores_strider.dart';
import 'strider_ui.dart';

/// Recebe apenas os registros já filtrados; o pace é ponderado pela distância.
class ResumoEstatisticasCorrida extends StatelessWidget {
  const ResumoEstatisticasCorrida({super.key, required this.atividades});
  final List<Map<String, dynamic>> atividades;

  @override
  Widget build(BuildContext context) {
    num total(String chave) => atividades.fold<num>(0, (s, a) {
      final v = a[chave];
      return s + (v is num && v.isFinite && v >= 0 ? v : 0);
    });
    final km = total('km'), segundos = total('seconds');
    final calorias = atividades
        .where(
          (a) =>
              a['kcal'] is num &&
              (a['kcal'] as num).isFinite &&
              (a['kcal'] as num) >= 0,
        )
        .length;
    final metricas = <(IconData, String, String)>[
      (Icons.directions_run_rounded, 'Atividades', '${atividades.length}'),
      (Icons.route_outlined, 'Distância', '${km.toStringAsFixed(2)} km'),
      (Icons.timer_outlined, 'Tempo acumulado', tempoFeed(segundos)),
      (
        Icons.speed_outlined,
        'Ritmo médio',
        km > 0 && segundos > 0 ? '${paceFeed(km, segundos)} /km' : '—',
      ),
      (
        Icons.local_fire_department_outlined,
        'Calorias',
        calorias == 0 ? '—' : '${total('kcal').round()} kcal',
      ),
      (
        Icons.straighten_outlined,
        'Distância média',
        atividades.isEmpty
            ? '—'
            : '${(km / atividades.length).toStringAsFixed(2)} km',
      ),
      (
        Icons.timelapse_outlined,
        'Tempo médio por atividade',
        atividades.isEmpty ? '—' : tempoFeed(segundos / atividades.length),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final colunas =
                constraints.maxWidth < 300 ||
                    MediaQuery.textScalerOf(context).scale(14) > 20
                ? 1
                : 2;
            final largura =
                (constraints.maxWidth - (colunas - 1) * 12) / colunas;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final m in metricas)
                  SizedBox(
                    width: largura,
                    child: PremiumCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(m.$1, color: verdeStrider, size: 22),
                          const SizedBox(height: 12),
                          Text(
                            m.$3,
                            style: StriderUI.metricaCorrida.copyWith(
                              fontSize: 24,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextoStrider(
                            m.$2,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (calorias < atividades.length)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: TextoStrider(
              'Calorias: somente valores registrados nas atividades.',
              style: TextStyle(fontSize: 12, color: Colors.white60),
            ),
          ),
      ],
    );
  }
}

class FiltrosEstatisticasCorrida extends StatelessWidget {
  const FiltrosEstatisticasCorrida({
    super.key,
    required this.periodo,
    required this.aoSelecionar,
    required this.aoEscolherIntervalo,
    this.intervalo,
  });
  final String periodo;
  final DateTimeRange? intervalo;
  final ValueChanged<String> aoSelecionar;
  final ValueChanged<DateTimeRange> aoEscolherIntervalo;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final p in ['Diário', 'Semanal', 'Mensal', 'Todo o histórico'])
        ChoiceChip(
          label: TextoStrider(p),
          selected: periodo == p,
          onSelected: (_) => aoSelecionar(p),
        ),
      ActionChip(
        avatar: const Icon(
          Icons.date_range_outlined,
          size: 18,
          color: verdeStrider,
        ),
        backgroundColor: periodo == 'Personalizado'
            ? StriderUI.selectedSurface
            : null,
        label: TextoStrider(
          periodo == 'Personalizado' && intervalo != null
              ? '${_data(intervalo!.start)} – ${_data(intervalo!.end)}'
              : 'Escolher intervalo',
        ),
        onPressed: () async {
          final hoje = DateUtils.dateOnly(DateTime.now());
          final resultado = await showDateRangePicker(
            context: context,
            firstDate: DateTime(2000),
            lastDate: hoje,
            initialDateRange: intervalo,
            locale: IdiomaInterface.de(context),
            builder: (context, child) => Theme(
              data: Theme.of(context).copyWith(
                colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: verdeStrider,
                  onPrimary: Colors.black,
                ),
                datePickerTheme: DatePickerThemeData(
                  rangePickerHeaderHeadlineStyle: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontSize: 20),
                  headerHeadlineStyle: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontSize: 20),
                  rangeSelectionBackgroundColor: verdeStrider.withValues(
                    alpha: .22,
                  ),
                  dayBackgroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? verdeStrider
                        : null,
                  ),
                  dayForegroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? Colors.black
                        : null,
                  ),
                ),
              ),
              child: child!,
            ),
          );
          if (resultado != null && context.mounted) {
            aoEscolherIntervalo(resultado);
          }
        },
      ),
    ],
  );
}

String _data(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
