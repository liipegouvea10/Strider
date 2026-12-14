import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strider/l10n/texto_strider.dart';
import 'package:strider/planilhas/componentes_planilha.dart';
import 'package:strider/ui/idioma_strider.dart';
import 'package:strider/ui/seletor_idioma.dart';
import 'package:strider/ui/strider_bottom_bar.dart';

void main() {
  testWidgets('segue o aparelho, muda em configurações e salva a escolha', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.localesTestValue = const [Locale('en', 'GB')];
    addTearDown(dispatcher.clearLocalesTestValue);
    addTearDown(() => IdiomaStrider.atual.value = IdiomaStrider.sistema);
    await IdiomaStrider.carregar();

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ValueListenableBuilder<IdiomaStrider>(
        valueListenable: IdiomaStrider.atual,
        builder: (_, idioma, _) => MaterialApp(
          locale: idioma.locale,
          supportedLocales: IdiomaStrider.suportados,
          localizationsDelegates: const [
            IdiomaInterface.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Scaffold(
            body: Column(
              children: [
                const AcessoIdioma(),
                Builder(
                  builder: (context) =>
                      Text(dataPlanilha(DateTime(2027, 1, 15), context)),
                ),
              ],
            ),
            bottomNavigationBar: StriderBottomBar(
              selectedIndex: 0,
              onDestinationSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('January 15'), findsOneWidget);
    expect(find.text('Language', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Language', findRichText: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Español'));
    await tester.pumpAndSettle();
    expect(
      find.text('Elige el idioma de Strider.', findRichText: true),
      findsOneWidget,
    );
    expect(
      (await SharedPreferences.getInstance()).getString(IdiomaStrider.chave),
      'es',
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Clasificación'), findsOneWidget);
    expect(find.text('15 de enero'), findsOneWidget);
    await tester.tap(find.text('Idioma', findRichText: true));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Português (Brasil)'));
    await tester.pumpAndSettle();
    expect(find.text('Escolha o idioma do Strider.'), findsOneWidget);
    await tester.tap(find.text('Idioma do celular'));
    await tester.pumpAndSettle();
    expect(
      find.text('Choose the language for Strider.', findRichText: true),
      findsOneWidget,
    );
    expect(
      (await SharedPreferences.getInstance()).getString(IdiomaStrider.chave),
      isNull,
    );
    expect(tester.takeException(), isNull);
  });
}
