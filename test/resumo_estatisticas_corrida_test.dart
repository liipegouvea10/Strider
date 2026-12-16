import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/l10n/texto_strider.dart';
import 'package:strider/telas/historico_estatisticas.dart';
import 'package:strider/ui/cores_strider.dart';
import 'package:strider/ui/resumo_estatisticas_corrida.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  test('custom range includes both dates and excludes next midnight', () {
    final rows = [
      for (final d in [
        '2026-11-30T23:59:59',
        '2026-12-01T00:00:00',
        '2026-12-05T23:59:59',
        '2026-12-06T00:00:00',
      ])
        {'data': d},
    ];
    expect(
      filtrarHistorico(
        rows,
        'Personalizado',
        DateTime(2026, 12, 16),
        intervalo: DateTimeRange(
          start: DateTime(2026, 12, 1),
          end: DateTime(2026, 12, 5),
        ),
      ).length,
      2,
    );
    expect(
      filtrarHistorico(
        rows,
        'Personalizado',
        DateTime(2026, 12, 16),
        intervalo: DateTimeRange(
          start: DateTime(2026, 12, 5),
          end: DateTime(2026, 12, 5),
        ),
      ).length,
      1,
    );
  });

  for (final idioma in ['pt', 'en', 'es']) {
    testWidgets('metrics and calendar fit narrow layout in $idioma', (t) async {
      t.view.physicalSize = const Size(320, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          locale: Locale(idioma),
          supportedLocales: const [Locale('pt'), Locale('en'), Locale('es')],
          localizationsDelegates: const [
            IdiomaInterface.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              children: [
                FiltrosEstatisticasCorrida(
                  periodo: 'Todo o histórico',
                  aoSelecionar: (_) {},
                  aoEscolherIntervalo: (_) {},
                ),
                const ResumoEstatisticasCorrida(
                  atividades: [
                    {'km': 1, 'seconds': 600, 'kcal': 80},
                    {'km': 9, 'seconds': 2700, 'kcal': 600},
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('10.00 km'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.tap(find.byType(ActionChip));
      await t.pumpAndSettle();
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
      final contexto = t.element(find.byType(DateRangePickerDialog));
      expect(Theme.of(contexto).colorScheme.primary, verdeStrider);
      expect(t.takeException(), isNull);
    });
  }
}
