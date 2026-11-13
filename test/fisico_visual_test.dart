import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/telas/tela_dados_fisicos.dart';
import 'package:strider/ui/metricas_corrida.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  testWidgets(
    'onboarding e quatro métricas cabem em celular com fonte ampliada',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await (FontLoader('Montserrat')
            ..addFont(rootBundle.load('assets/fonts/Montserrat-Regular.ttf'))
            ..addFont(rootBundle.load('assets/fonts/Montserrat-Bold.ttf'))
            ..addFont(rootBundle.load('assets/fonts/Montserrat-Black.ttf')))
          .load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      const output = String.fromEnvironment('STRIDER_FISICO_VISUAL_OUTPUT');
      for (final e in <String, Widget>{
        'onboarding': const TelaDadosFisicos(),
        'kcal': Scaffold(
          appBar: AppBar(title: const Text('STRIDER LIVE GPS')),
          body: const Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  'Prévia · dados fictícios',
                  style: TextStyle(color: Colors.white54),
                ),
                SizedBox(height: 20),
                MetricasCorrida(
                  distancia: '5.00',
                  tempo: '30:00',
                  ritmo: '6\'00"/km',
                  kcal: '342',
                ),
              ],
            ),
          ),
        ),
      }.entries) {
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: StriderUI.theme,
              home: e.value,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (output.isNotEmpty) {
          final render =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final img = await render.toImage(pixelRatio: 1.5);
            final data = (await img.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await File(
              '$output/strider-fisico-${e.key}.png',
            ).writeAsBytes(data.buffer.asUint8List());
            img.dispose();
          });
        }
      }
      tester.view.physicalSize = const Size(320, 720);
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(20),
                child: MetricasCorrida(
                  distancia: '42.20',
                  tempo: '12:59:59',
                  ritmo: '10\'00"/km',
                  kcal: '10000',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('KCAL QUEIMADAS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
