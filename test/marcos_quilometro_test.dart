import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/l10n/catalogo.dart';
import 'package:strider/l10n/texto_strider.dart';
import 'package:strider/modelos/marcos_quilometro.dart';
import 'package:strider/ui/celebracao_quilometros.dart';

void main() {
  test(
    'each completed integer occurs once, including multiple crossed marks',
    () {
      final marcos = MarcosQuilometro();
      marcos.observar(.999999);
      expect(marcos.retirar(), isNull);
      marcos.observar(1);
      expect(marcos.retirar(), 1);
      for (final km in [1.0, 1.2, .9, double.nan, double.infinity, -2.0]) {
        marcos.observar(km);
        expect(marcos.retirar(), isNull);
      }
      marcos.observar(4.1);
      expect([marcos.retirar(), marcos.retirar(), marcos.retirar()], [2, 3, 4]);
      expect(marcos.retirar(), isNull);
    },
  );

  test('recovery and background do not replay old milestones', () {
    final marcos = MarcosQuilometro(recuperado: 12);
    marcos.observar(12.9);
    expect(marcos.retirar(), isNull);
    marcos.observar(16.1);
    marcos.manterApenasUltimo();
    expect(marcos.retirar(), 16);
    expect(marcos.retirar(), isNull);
    marcos.observar(17);
    marcos.descartarPendentes();
    expect(marcos.retirar(), isNull);
    marcos.observar(18);
    expect(marcos.retirar(), 18);
  });

  test(
    'unbounded messages repeat safely, special only every five; all localized',
    () {
      for (var km = 1; km <= 10000; km++) {
        expect(marcoQuilometroEspecial(km), km % 5 == 0);
        final incentivo = incentivoQuilometro(km);
        for (final chave in [incentivo.titulo, incentivo.apoio]) {
          expect(catalogoStrider[chave]?.$1, isNotEmpty);
          expect(catalogoStrider[chave]?.$2, isNotEmpty);
        }
      }
    },
  );

  Widget tela({
    double km = 0,
    String id = 'corrida',
    bool ativa = true,
    int recuperado = 0,
    int segundos = 317,
    double escala = 1,
    Locale locale = const Locale('pt', 'BR'),
  }) => MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(escala)),
      child: child!,
    ),
    locale: locale,
    supportedLocales: const [Locale('pt', 'BR'), Locale('en'), Locale('es')],
    localizationsDelegates: const [
      IdiomaInterface.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Text('GPS recording'),
          Positioned.fill(
            child: CelebracaoQuilometros(
              corridaId: id,
              distanciaKm: km,
              segundos: segundos,
              ativa: ativa,
              recuperado: recuperado,
            ),
          ),
        ],
      ),
    ),
  );

  testWidgets('auto returns, no repeat after pause, new run resets watermark', (
    t,
  ) async {
    await t.pumpWidget(tela());
    await t.pumpWidget(tela(km: .99));
    expect(find.text('CADA PASSO,\nUMA CONQUISTA.'), findsNothing);
    await t.pumpWidget(tela(km: 1));
    await t.pump();
    expect(find.text('CADA PASSO,\nUMA CONQUISTA.'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    await t.pumpWidget(tela(km: 1.05, segundos: 318));
    expect(find.text(' · 5:18'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 3100));
    await t.pump();
    expect(find.text('CADA PASSO,\nUMA CONQUISTA.'), findsNothing);
    await t.pumpWidget(tela(km: 1.01, ativa: false));
    await t.pumpWidget(tela(km: 1.01));
    await t.pump();
    expect(find.text('CADA PASSO,\nUMA CONQUISTA.'), findsNothing);
    await t.pumpWidget(tela(id: 'nova'));
    await t.pumpWidget(tela(km: 1, id: 'nova'));
    await t.pump();
    expect(find.text('CADA PASSO,\nUMA CONQUISTA.'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('recovered run, background, disposal and special milestone', (
    t,
  ) async {
    await t.pumpWidget(tela(km: 3.8, recuperado: 3));
    await t.pump();
    expect(find.byTooltip('Voltar à corrida'), findsNothing);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pumpWidget(tela(km: 4.1, recuperado: 3));
    await t.pumpWidget(tela(km: 5.1, recuperado: 3));
    expect(find.text('MARCO ESPECIAL'), findsNothing);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await t.pump();
    expect(find.text('MARCO ESPECIAL'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 3900));
    expect(find.text('MARCO ESPECIAL'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(find.text('MARCO ESPECIAL'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 8));
    expect(t.takeException(), isNull);
  });

  testWidgets('layouts and translations fit narrow, landscape and large text', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    for (final size in [
      const Size(320, 600),
      const Size(390, 844),
      const Size(844, 390),
    ]) {
      t.view.physicalSize = size;
      for (final lang in ['pt', 'en', 'es']) {
        for (final grande in [false, true]) {
          await t.pumpWidget(const SizedBox());
          final app = tela(
            km: 125,
            recuperado: 124,
            locale: Locale(lang),
            escala: grande ? 1.8 : 1,
          );
          await t.pumpWidget(
            MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(grande ? 1.8 : 1),
              ),
              child: app,
            ),
          );
          await t.pump();
          await t.pump(const Duration(seconds: 2));
          expect(
            t.takeException(),
            isNull,
            reason: '$size $lang large=$grande',
          );
          await t.tap(find.byType(IconButton));
          await t.pumpWidget(const SizedBox());
        }
      }
    }
  });
}
