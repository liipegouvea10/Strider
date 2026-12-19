import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/telas/detalhes_corrida.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/compartilhamento/tela_compartilhar_atividade.dart';

Map<String, dynamic> fixture() => {
  'km': 2.3,
  'seconds': 998,
  'route': [
    {'x': .1, 'y': .2},
    {'x': .4, 'y': .35},
    {'x': .6, 'y': .2},
    {'x': .8, 'y': .8},
  ],
  'atividade': {
    'title': 'Minha corrida personalizada',
    'kcal': 173,
    'splits': [
      {'m': 1000, 's': 469, 'e': 0},
      {'m': 1000, 's': 360, 'e': 0},
      {'m': 300, 's': 169, 'e': 13},
    ],
    'pace_series': [360, 340, 469, 400, 450, 320, 500, 370, 469, 360, 430],
    'media': [],
  },
};
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final family in ['BarlowCondensed', 'PlusJakartaSans']) {
      final loader = FontLoader(family);
      for (final weight in [
        'Regular',
        'Medium',
        'SemiBold',
        'Bold',
        'ExtraBold',
      ]) {
        loader.addFont(
          rootBundle.load('assets/fonts/sport/$family-$weight.ttf'),
        );
      }
      await loader.load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  test('global typography uses the same interface family offline', () async {
    final theme = StriderUI.theme;
    expect(
      theme.textTheme.headlineLarge!.fontFamily,
      startsWith('PlusJakartaSans'),
    );
    expect(
      theme.textTheme.headlineLarge!.fontFeatures,
      contains(const ui.FontFeature.tabularFigures()),
    );
    expect(
      theme.textTheme.bodyMedium!.fontFamily,
      startsWith('PlusJakartaSans'),
    );
    expect(theme.textTheme.bodyMedium!.fontWeight, FontWeight.w500);
    expect(StriderUI.number.fontFamily, 'PlusJakartaSans');
  });
  testWidgets(
    'details preserve title, six metrics, partial km and share destination',
    (t) async {
      await t.pumpWidget(
        MaterialApp(theme: StriderUI.theme, home: DetalhesCorrida(fixture())),
      );
      await t.pumpAndSettle();
      expect(find.text('Minha corrida personalizada'), findsOneWidget);
      expect(find.text('SEU DESEMPENHO'), findsOneWidget);
      expect(find.text('2.30 km'), findsOneWidget);
      expect(find.text('173 kcal'), findsOneWidget);
      expect(find.text('13 m'), findsAtLeastNWidgets(1));
      expect(find.text('3'), findsOneWidget);
      expect(
        find.widgetWithText(OutlinedButton, 'Compartilhar corrida'),
        findsNothing,
      );
      await t.scrollUntilVisible(
        find.text('0.3 km'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('7:49'), findsOneWidget);
      expect(find.text('6:00'), findsOneWidget);
      expect(find.text('2min 49s'), findsOneWidget);
      final grafico = find.byKey(const ValueKey('grafico-ritmo-interativo'));
      await t.scrollUntilVisible(
        grafico,
        140,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tapAt(t.getTopLeft(grafico) + const Offset(2, 20));
      await t.pump();
      expect(find.text('6:00 /km'), findsOneWidget);
      await t.tap(find.byTooltip('Compartilhar corrida'));
      await t.pumpAndSettle();
      expect(find.byType(TelaCompartilharAtividade), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  for (final scale in [1.0, 2.0]) {
    testWidgets('details fit a 320px device at text scale $scale', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final data = fixture();
      (data['atividade'] as Map)['title'] =
          'Um título personalizado longo que deve continuar visível na atividade';
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: DetalhesCorrida(data),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('grafico-ritmo-titulo')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
  testWidgets(
    'legacy activity keeps missing metrics explicit rather than inventing values',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: const DetalhesCorrida({'km': 1, 'seconds': 300}),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('0 kcal'), findsNothing);
      await t.scrollUntilVisible(
        find.text('Esta atividade não tem parciais registradas.'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Esta atividade não tem parciais registradas.'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('render details preview for visual inspection', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 1300));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: StriderUI.theme,
          home: DetalhesCorrida(fixture()),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    await t.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final f = File('build/qa/detalhes-atividade.png');
      await f.parent.create(recursive: true);
      await f.writeAsBytes(bytes!.buffer.asUint8List());
    });
  });
}
