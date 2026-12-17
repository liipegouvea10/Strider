import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/moldura_premium.dart';

Future<Uint8List> _pixels(WidgetTester t, GlobalKey area) async {
  final foto =
      area.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await t.runAsync(() async {
    final imagem = await foto.toImage();
    try {
      final dados = (await imagem.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      return dados.buffer.asUint8List();
    } finally {
      imagem.dispose();
    }
  }))!;
}

void main() {
  test('o catálogo mantém os limites e IDs registrados no servidor', () {
    const distancias = <int>[5, 10, 50, 100, 200, 500, 1000];
    const catalogo = EstiloMoldura.catalogo;
    expect(catalogo.where((m) => m.km != null).map((m) => m.km), distancias);
    for (final km in distancias) {
      final estilo = EstiloMoldura.obter('${km}km');
      expect(estilo.km, km);
      expect(estilo.liberada(km - .01, true), isFalse);
      expect(estilo.liberada(km, false), isTrue);
    }
    expect(catalogo.where((m) => m.exclusiva).map((m) => m.id).toSet(), {
      'paid_neon_cyber',
      'paid_fogo',
      'paid_elite',
      'paid_royal_blue',
      'paid_aurora',
      'paid_stealth',
    });
    for (final estilo in catalogo.where((m) => m.exclusiva)) {
      expect(estilo.liberada(1000, false), isFalse);
      expect(estilo.liberada(0, true), isTrue);
    }
  });

  testWidgets('os 13 desenhos preservam o centro e cabem no espaço do avatar', (
    t,
  ) async {
    final area = GlobalKey();
    final imagens = <int>{};
    const extensao = 17;
    const foto = 120;
    const lado = foto + 2 * extensao;
    for (final estilo in EstiloMoldura.catalogo.skip(1)) {
      await t.pumpWidget(
        MaterialApp(
          home: Center(
            child: RepaintBoundary(
              key: area,
              child: Padding(
                padding: const EdgeInsets.all(17),
                child: MolduraPremium(
                  id: estilo.id,
                  radius: foto / 2,
                  child: const ColoredBox(color: Color(0xFFFF00FF)),
                ),
              ),
            ),
          ),
        ),
      );
      final pixels = await _pixels(t, area);
      int canal(int x, int y, int componente) =>
          pixels[(y * lado + x) * 4 + componente];
      expect(canal(0, 0, 3), 0, reason: estilo.id);
      expect(canal(0, lado - 1, 3), 0, reason: estilo.id);
      expect(canal(lado - 1, lado - 1, 3), 0, reason: estilo.id);
      expect(canal(lado - 1, 0, 3), 0, reason: estilo.id);
      const meio = lado ~/ 2;
      expect(
        pixels.sublist((meio * lado + meio) * 4, (meio * lado + meio + 1) * 4),
        [255, 0, 255, 255],
        reason: estilo.id,
      );
      expect(canal(meio, extensao + 1, 3), 255, reason: estilo.id);
      expect(canal(meio, extensao - 1, 3), greaterThan(0), reason: estilo.id);
      expect(imagens.add(Object.hashAll(pixels)), isTrue, reason: estilo.id);
    }
    expect(imagens, hasLength(13));
    expect(t.takeException(), isNull);
  });
}
