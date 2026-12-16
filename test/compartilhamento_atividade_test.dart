import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:strider/compartilhamento/cartao_atividade.dart';
import 'package:strider/compartilhamento/dados_compartilhamento.dart';
import 'package:strider/compartilhamento/exportacao_atividade.dart';
import 'package:strider/compartilhamento/tela_compartilhar_atividade.dart';
import 'package:strider/telas/detalhes_corrida.dart';
import 'package:strider/ui/feedback_strider.dart';

final atividade = <String, dynamic>{
  'distanciaKm': 7.13,
  'segundosTotais': 2632,
  'atividade': {'title': 'Minha corrida real', 'kcal': 436},
  'rota': [
    {'lat': -22.9, 'lng': -43.2},
    {'lat': -22.901, 'lng': -43.201},
    {'lat': -22.902, 'lng': -43.2},
  ],
};

Future<Uint8List> png(WidgetTester tester, GlobalKey key) async {
  return (await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    try {
      return (await image.toByteData(
        format: ui.ImageByteFormat.png,
      ))!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }))!;
}

void main() {
  setUpAll(() async {
    final font = FontLoader('BarlowCondensed')
      ..addFont(
        rootBundle.load('assets/fonts/sport/BarlowCondensed-Regular.ttf'),
      )
      ..addFont(rootBundle.load('assets/fonts/sport/BarlowCondensed-Bold.ttf'));
    await font.load();
  });
  test('Métricas reais, legado sem calorias e GPS inválido', () {
    final dados = DadosCompartilhamento(atividade);
    expect(dados.distancia, '7,13 km');
    expect(dados.ritmo, '6:09 /km');
    expect(dados.tempo, '43 min 52 s');
    expect(dados.calorias, '436 kcal');
    final legado = DadosCompartilhamento({
      'km': 1.88,
      'seconds': 510,
      'route': [
        {'x': 0, 'y': 0},
        {'x': 1, 'y': 1},
      ],
      'rota': [
        {'lat': 400, 'lng': 0},
      ],
    });
    expect(legado.calorias, '—');
    expect(legado.ritmo, '4:31 /km');
    expect(legado.coordenadas, isEmpty);
    expect(legado.pontos.length, 2);
    expect(DadosCompartilhamento({'km': double.nan, 'seconds': -2}).ritmo, '—');
  });
  for (final modelo in [0, 1, 3]) {
    testWidgets(
      'Modelo ${modelo + 1}: PNG 1080x1920 com alfa real, sem xadrez/borda',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(400, 760));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final key = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              backgroundColor: Colors.red,
              body: Center(
                child: CustomPaint(
                  painter: const XadrezTransparencia(),
                  child: RepaintBoundary(
                    key: key,
                    child: CartaoAtividade(
                      dados: DadosCompartilhamento(atividade),
                      modelo: modelo,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final bytes = await png(tester, key);
        final decoded = img.decodePng(bytes)!;
        expect(decoded.width, 1080);
        expect(decoded.height, 1920);
        expect(decoded.getPixel(0, 0).a, 0);
        expect(decoded.getPixel(1079, 1919).a, 0);
        var transparentes = 0, visiveis = 0;
        for (var y = 0; y < decoded.height; y += 5) {
          for (var x = 0; x < decoded.width; x += 5) {
            if (decoded.getPixel(x, y).a == 0) {
              transparentes++;
            } else {
              visiveis++;
            }
          }
        }
        expect(transparentes, greaterThan(visiveis));
        expect(visiveis, greaterThan(200));
        final path =
            '${Directory.systemTemp.path}/strider-share-model-${modelo + 1}.png';
        await tester.runAsync(() => File(path).writeAsBytes(bytes));
        // Errors are reported with their originating render object.
      },
    );
  }
  testWidgets(
    'Carrossel compacto, acessibilidade e mapa ausente não exporta falso mapa',
    (tester) async {
      tester.view.resetPhysicalSize();
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.8)),
            child: child!,
          ),
          home: const TelaCompartilharAtividade(
            atividade: {'km': 1.88, 'seconds': 510},
          ),
        ),
      );
      expect(find.text('Copiar'), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(-280, 0));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(PageView), const Offset(-280, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sem coordenadas GPS'), findsOneWidget);
      final copy = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.copy_outlined),
      );
      expect(copy.onPressed, isNull);
      // Errors are reported with their originating render object.
    },
  );
  testWidgets('Detalhes e resumo pós-treino oferecem Compartilhar corrida', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: DetalhesCorrida({'km': 1.88, 'seconds': 510})),
    );
    await tester.tap(find.byTooltip('Compartilhar corrida'));
    await tester.pumpAndSettle();
    expect(find.byType(TelaCompartilharAtividade), findsOneWidget);
    var clicou = false;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        home: TreinoConcluido(
          km: 1,
          tempo: '5 min',
          pace: '5:00',
          onCompartilhar: () => clicou = true,
        ),
      ),
    );
    await tester.tap(find.text('Compartilhar corrida'));
    expect(clicou, isTrue);
  });
  testWidgets(
    'Montagem Stories preserva foto, permite arrastar e exporta PNG opaco',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final base = img.Image(width: 360, height: 640)
        ..clear(img.ColorRgb8(0, 0, 255));
      final sticker = img.Image(width: 100, height: 100, numChannels: 4);
      img.fillRect(
        sticker,
        x1: 30,
        y1: 30,
        x2: 70,
        y2: 70,
        color: img.ColorRgba8(255, 0, 0, 255),
      );
      final dir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('strider-share-test-'),
      );
      addTearDown(() => dir!.delete(recursive: true));
      final photo = File('${dir!.path}/photo.png');
      await tester.runAsync(() => photo.writeAsBytes(img.encodePng(base)));
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      final context = tester.element(find.byType(SizedBox).first);
      final stickerBytes = img.encodePng(sticker);
      await tester.runAsync(() async {
        await precacheImage(FileImage(photo), context);
        await precacheImage(MemoryImage(stickerBytes), context);
      });
      await tester.pumpWidget(
        MaterialApp(
          home: MontagemAtividade(foto: photo, adesivo: stickerBytes),
        ),
      );
      await tester.pumpAndSettle();
      final boundary = find
          .ancestor(
            of: find.byType(Image).first,
            matching: find.byType(RepaintBoundary),
          )
          .first;
      final key = tester.widget<RepaintBoundary>(boundary).key! as GlobalKey;
      final before = img.decodePng(await png(tester, key))!;
      expect(before.width, 1080);
      expect(before.height, 1920);
      expect(before.getPixel(0, 0).b, 255);
      expect(before.getPixel(0, 0).a, 255);
      expect(before.getPixel(540, 960).r, 255);
      await tester.dragFrom(tester.getCenter(boundary), const Offset(100, 0));
      await tester.pumpAndSettle();
      final after = img.decodePng(await png(tester, key))!;
      expect(after.getPixel(540, 960).b, 255);
      final center = tester.getCenter(boundary);
      final one = await tester.startGesture(
        center - const Offset(25, 0),
        pointer: 1,
      );
      final two = await tester.startGesture(
        center + const Offset(25, 0),
        pointer: 2,
      );
      await tester.pump();
      await one.moveTo(center - const Offset(65, 0));
      await two.moveTo(center + const Offset(65, 0));
      await tester.pump();
      await one.up();
      await two.up();
      await tester.pumpAndSettle();
      final zoomed = img.decodePng(await png(tester, key))!;
      int vermelhos(img.Image image) {
        var n = 0;
        for (var y = 0; y < image.height; y += 8) {
          for (var x = 0; x < image.width; x += 8) {
            final p = image.getPixel(x, y);
            if (p.r > 200 && p.b < 50) n++;
          }
        }
        return n;
      }

      expect(vermelhos(zoomed), greaterThan(vermelhos(after)));
      await tester.runAsync(
        () => File(
          '${Directory.systemTemp.path}/strider-share-composition.png',
        ).writeAsBytes(img.encodePng(after)),
      );
    },
  );
  testWidgets(
    'Salvar envia os bytes PNG originais à galeria, sem recompor fundo',
    (tester) async {
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('gal'),
        (call) async {
          calls.add(call);
          return call.method == 'requestPermission' ? true : null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('gal'),
          null,
        ),
      );
      final bytes = img.encodePng(
        img.Image(width: 20, height: 20, numChannels: 4),
      );
      await ExportacaoAtividade.executar(
        1,
        bytes,
        const Rect.fromLTWH(0, 0, 50, 50),
      );
      expect(calls.map((c) => c.method), [
        'requestPermission',
        'putImageBytes',
      ]);
      final sent = calls.last.arguments['bytes'] as Uint8List;
      expect(sent, bytes);
      expect(img.decodePng(sent)!.getPixel(0, 0).a, 0);
    },
  );
}
