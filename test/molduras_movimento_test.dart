import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/moldura_premium.dart';

void main() {
  testWidgets(
    'a foto circular fica abaixo do PNG e Sem moldura remove a sobreposição',
    (t) async {
      for (final (id, radius) in [
        ('5km', 52.0),
        ('paid_royal_blue', 44.0),
        ('paid_aurora', 24.0),
        ('Padrao', 44.0),
      ]) {
        await t.pumpWidget(
          MaterialApp(
            home: Center(
              child: MolduraPremium(
                id: id,
                radius: radius,
                child: const CircleAvatar(),
              ),
            ),
          ),
        );
        final photo = find.byType(ClipOval);
        expect(photo, findsOneWidget);
        final bounds = t.getRect(find.byType(MolduraPremium));
        final crop = t.getRect(photo);
        expect(bounds.size, Size.square(2 * radius));
        expect(crop.center, bounds.center);
        expect(
          crop.width,
          closeTo(2 * radius * EstiloMoldura.obter(id).fracaoFoto, .01),
        );
        expect(
          find.byType(Image),
          id == 'Padrao' ? findsNothing : findsOneWidget,
        );
        expect(t.takeException(), isNull);
      }
    },
  );
}
