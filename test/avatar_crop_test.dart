import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:strider/telas/tela_recortar_avatar.dart';

void main() {
  testWidgets(
    'avatar permite ajustar e exporta foto quadrada sem áreas vazias',
    (tester) async {
      final image = img.Image(width: 800, height: 400);
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          image.setPixelRgb(x, y, x < 400 ? 255 : 0, 0, x < 400 ? 0 : 255);
        }
      }
      Uint8List? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<Uint8List>(
                    MaterialPageRoute(
                      builder: (_) => TelaRecortarAvatar(
                        bytes: Uint8List.fromList(img.encodePng(image)),
                      ),
                    ),
                  );
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pump();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(find.text('Salvar foto'), findsOneWidget);
      final crop = find.byType(ClipOval);
      await tester.drag(crop, const Offset(800, 0));
      await tester.pump();
      final center = tester.getCenter(crop);
      final first = await tester.startGesture(
        center - const Offset(35, 0),
        pointer: 1,
      );
      final second = await tester.startGesture(
        center + const Offset(35, 0),
        pointer: 2,
      );
      await first.moveTo(center - const Offset(80, 0));
      await second.moveTo(center + const Offset(80, 0));
      await first.up();
      await second.up();
      await tester.pump();
      await tester.tap(find.text('Salvar foto'));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(result, isNotNull);
      final output = img.decodePng(result!)!;
      expect(output.width, 512);
      expect(output.height, 512);
      expect(output.getPixel(256, 256).r, greaterThan(240));
      expect(output.getPixel(256, 256).b, lessThan(15));
      expect(output.getPixel(0, 0).a, 255);
      expect(output.getPixel(511, 511).a, 255);
      expect(tester.takeException(), isNull);
    },
  );
}
