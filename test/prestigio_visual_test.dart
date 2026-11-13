import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/modelos/progressao_corrida.dart';
import 'package:strider/ui/painel_patente.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  testWidgets(
    'perfil com Imortal e painel de prestígio cabe com texto ampliado',
    (tester) async {
      tester.view.physicalSize = const Size(390, 900);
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
      const output = String.fromEnvironment('STRIDER_PRESTIGIO_VISUAL_OUTPUT');
      for (final prestige in [0, 5]) {
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: StriderUI.theme,
              home: MediaQuery(
                data: const MediaQueryData(
                  disableAnimations: true,
                  textScaler: TextScaler.linear(1.15),
                ),
                child: Scaffold(
                  appBar: AppBar(title: const Text('Perfil · Strider')),
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        StriderAvatar(
                          avatar: '🏃',
                          radius: 52,
                          frameId: prestige == 5 ? 'Imortal' : 'Ouro',
                          prestigio: prestige,
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Corredor Strider',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 24),
                        PainelPatente(
                          progressao: ProgressaoCorrida(
                            kmCarreira: prestige == 5 ? 5250 : 1000,
                            kmBase: prestige == 5 ? 5000 : 0,
                            prestigio: prestige,
                          ),
                          corridas: 160,
                          onPrestigio: () {},
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (output.isNotEmpty) {
          final render =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await render.toImage(pixelRatio: 1.5);
            final bytes = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await File(
              '$output/strider-prestigio-$prestige.png',
            ).writeAsBytes(bytes.buffer.asUint8List());
            image.dispose();
          });
        }
      }
    },
  );
}
