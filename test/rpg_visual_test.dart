import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:strider/servico_competicao.dart';
import 'package:strider/servico_permissoes_corrida.dart';
import 'package:strider/telas/tela_aquecimento_permissoes.dart';
import 'package:strider/ui/prateleira_trofeus.dart';
import 'package:strider/ui/strider_ui.dart';

class _PermissionPreview extends PermissoesCorrida {
  @override
  bool get android => true;
  @override
  Future<bool> gpsAtivo() async => true;
  @override
  Future<bool?> notificacoesAtivas() async => false;
  @override
  Future<bool?> bateriaSemOtimizacao() async => false;

  @override
  Future<LocationPermission> estado() async => LocationPermission.denied;
}

class _TrophyPreview extends ServicoCompeticao {
  @override
  Future<Map<String, dynamic>> ler(
    String rpc, [
    Map<String, dynamic> params = const {},
  ]) async => {
    'items': trofeusCorrida
        .map(
          (t) => {
            'id': t['id'],
            'unlocked': [
              'rpg_sunrise',
              'rpg_streak',
              'rpg_wind',
            ].contains(t['id']),
          },
        )
        .toList(),
  };
}

void main() {
  testWidgets(
    'aquecimento e prateleira renderizam divulgação, recusa e medalhas',
    (tester) async {
      tester.view.physicalSize = const Size(430, 950);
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
      const output = String.fromEnvironment('STRIDER_RPG_VISUAL_OUTPUT');
      for (final entry in <String, Widget>{
        'aquecimento': TelaAquecimentoPermissoes(service: _PermissionPreview()),
        'trofeus': Scaffold(
          appBar: AppBar(title: const Text('Perfil · Strider')),
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: PrateleiraTrofeus(service: _TrophyPreview()),
            ),
          ),
        ),
      }.entries) {
        tester.view.physicalSize = Size(
          430,
          entry.key == 'aquecimento' ? 2200 : 950,
        );
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: StriderUI.theme,
              home: entry.value,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (output.isNotEmpty) {
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await render.toImage(pixelRatio: 1.5);
            final bytes = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await File(
              '$output/strider-rpg-${entry.key}.png',
            ).writeAsBytes(bytes.buffer.asUint8List());
            image.dispose();
          });
        }
      }
    },
  );
}
