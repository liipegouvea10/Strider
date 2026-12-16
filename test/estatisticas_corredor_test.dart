import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/l10n/texto_strider.dart';
import 'package:strider/telas/conteudo_perfil_publico.dart';
import 'package:strider/telas/estatisticas_corredor.dart';
import 'package:strider/ui/strider_ui.dart';
import 'feed_amigos_test.dart' show FakeFeed;

class EstatisticasFake extends FakeFeed {
  final offsets = <int>[];
  bool falhar = false;
  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn != 'strider_public_runs') return super.pagina(fn, params);
    if (falhar) throw StateError('offline');
    final offset = params['p_offset'] as int;
    offsets.add(offset);
    return {
      'count': 2,
      'items': [
        {
          'id': 'r$offset',
          'caption': 'Corrida $offset',
          'km': offset == 0 ? 1.0 : 9.0,
          'seconds': offset == 0 ? 600 : 2700,
          'kcal': offset == 0 ? 100 : null,
          'created_at': DateTime.now().toIso8601String(),
        },
      ],
    };
  }
}

Widget app(Widget body, {String idioma = 'pt', double escala = 1}) =>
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
        ).copyWith(textScaler: TextScaler.linear(escala)),
        child: child!,
      ),
      home: Scaffold(body: SingleChildScrollView(child: body)),
    );

void main() {
  test('week and month use calendar bounds and exclude invalid rows', () {
    final agora = DateTime(2026, 12, 16);
    final rows = [
      for (final data in [
        '2026-11-30',
        '2026-12-01',
        '2026-12-13',
        '2026-12-14',
        '2026-12-20',
        '2026-12-21',
        '2027-01-01',
      ])
        {'km': 1, 'seconds': 300, 'created_at': '${data}T12:00:00'},
      {'km': 1, 'seconds': 300, 'created_at': 'invalid'},
    ];
    expect(atividadesDoPeriodo(rows, 'Semanal', agora).length, 2);
    expect(atividadesDoPeriodo(rows, 'Mensal', agora).length, 5);
    expect(atividadesDoPeriodo(rows, 'Total', agora).length, 7);
  });

  testWidgets(
    'profile card opens summary, fetches all pages and uses weighted pace',
    (t) async {
      final s = EstatisticasFake();
      await t.pumpWidget(
        app(ProgressoPublico(id: 'a', service: s, nome: 'Ana')),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('SUA PATENTE'));
      await t.pumpAndSettle();
      expect(find.byType(EstatisticasCorredor), findsOneWidget);
      expect(s.offsets, [0, 1]);
      expect(find.text('5:30 /km'), findsOneWidget);
      expect(find.text('10.00 km'), findsOneWidget);
      expect(find.text('100 kcal'), findsOneWidget);
      await t.tap(find.text('Mensal'));
      await t.pumpAndSettle();
      expect(s.offsets, [0, 1]);
      expect(t.takeException(), isNull);
    },
  );

  for (final idioma in ['pt', 'en', 'es']) {
    testWidgets('summary fits narrow screen in $idioma with enlarged text', (
      t,
    ) async {
      t.view.physicalSize = const Size(320, 740);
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
          home: EstatisticasCorredor(
            id: 'a',
            service: EstatisticasFake(),
            nome: 'Nome de corredor bastante longo',
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.drag(find.byType(ListView), const Offset(0, -1200));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
