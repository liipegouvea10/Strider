import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/ui/painel_patente.dart';
import 'package:strider/modelos/progressao_corrida.dart';
import 'package:strider/telas/tela_amigos.dart';

void main() {
  testWidgets(
    'abas fixas e contadores continuam clicáveis em tela estreita e texto ampliado',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 1000);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      await (FontLoader('BarlowCondensed')
            ..addFont(
              rootBundle.load('assets/fonts/sport/BarlowCondensed-Regular.ttf'),
            )
            ..addFont(
              rootBundle.load(
                'assets/fonts/sport/BarlowCondensed-SemiBold.ttf',
              ),
            )
            ..addFont(
              rootBundle.load('assets/fonts/sport/BarlowCondensed-Bold.ttf'),
            ))
          .load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      final key = GlobalKey();
      String? aba, rede;
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: RepaintBoundary(
            key: key,
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 1000),
                textScaler: TextScaler.linear(1.5),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const EmblemaStrider(size: 52),
                      const SizedBox(height: 16),
                      ContadoresRede(
                        perfil: const {'followers': 12, 'following_count': 8},
                        onAbrir: (v) => rede = v,
                      ),
                      const SizedBox(height: 16),
                      AbasPerfil3D(
                        selecionada: 'Progresso',
                        onSelecionar: (v) => aba = v,
                      ),
                      const SizedBox(height: 20),
                      PainelPatente(
                        progressao: const ProgressaoCorrida(
                          kmCarreira: 3.6,
                          kmBase: 0,
                          prestigio: 0,
                        ),
                        corridas: 4,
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
      await t.pumpAndSettle();
      await t.tap(find.text('Troféus'));
      expect(aba, 'Troféus');
      await t.tap(find.text('Seguidores'));
      expect(rede, 'followers');
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.runAsync(() async {
        final picture =
            await (key.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        final bytes = await picture.toByteData(format: ui.ImageByteFormat.png);
        File(
          '${Directory.systemTemp.path}/strider3d-profile.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        picture.dispose();
      });
    },
  );
  test('próxima patente respeita os marcos existentes', () {
    for (final sample in [
      (0.0, 'Corredor'),
      (100.0, 'PRO'),
      (200.0, 'Elite'),
      (500.0, 'Lenda / Strider'),
    ]) {
      final p = ProgressaoCorrida(
        kmCarreira: sample.$1,
        kmBase: 0,
        prestigio: 0,
      );
      expect(p.proximaPatente, sample.$2);
      expect(p.textoProgresso, contains(sample.$2));
    }
  });
}
