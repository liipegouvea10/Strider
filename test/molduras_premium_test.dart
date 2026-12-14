import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/moldura_premium.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'as treze molduras têm centro transparente e escondem a borda da foto',
    () async {
      for (final m in EstiloMoldura.catalogo.skip(1)) {
        final data = await rootBundle.load(m.asset);
        final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        final image = (await codec.getNextFrame()).image;
        final bytes = (await image.toByteData())!;
        final size = image.width;
        expect(image.height, size, reason: m.id);
        final center = (size - 1) / 2;
        int alpha(int x, int y) => bytes.getUint8(4 * (y * size + x) + 3);

        for (final x in [0, size - 1]) {
          for (final y in [0, size - 1]) {
            expect(alpha(x, y), 0, reason: m.id);
          }
        }
        expect(alpha(center.round(), center.round()), 0, reason: m.id);

        final photoRadius = size * m.fracaoFoto / 2;
        for (var degrees = 0; degrees < 360; degrees++) {
          final angle = degrees * math.pi / 180;
          final x = (center + photoRadius * math.cos(angle)).round();
          final y = (center + photoRadius * math.sin(angle)).round();
          expect(alpha(x, y), greaterThanOrEqualTo(240), reason: m.id);
        }
        image.dispose();
        codec.dispose();
      }
    },
  );
}
