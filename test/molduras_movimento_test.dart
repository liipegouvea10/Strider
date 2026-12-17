import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strider/ui/moldura_premium.dart';

void main() {
  testWidgets('o aro respeita o tamanho do avatar e o recorte da foto', (
    t,
  ) async {
    for (final (id, radius) in [
      ('paid_fogo', 19.0),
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
              child: const SizedBox(),
            ),
          ),
        ),
      );
      final moldura = find.byType(MolduraPremium);
      final photo = find.descendant(
        of: moldura,
        matching: find.byType(ClipOval),
      );
      final pintor = find.descendant(
        of: moldura,
        matching: find.byType(CustomPaint),
      );
      final bounds = t.getRect(moldura);
      final crop = t.getRect(photo);
      expect(bounds.size, Size.square(2 * radius));
      expect(crop.center, bounds.center);
      expect(crop.size, bounds.size);
      expect(pintor, id == 'Padrao' ? findsNothing : findsOneWidget);
      if (id != 'Padrao') {
        expect(t.getRect(pintor).center, crop.center);
        expect(t.getRect(pintor).contains(crop.topLeft), isTrue);
        expect(t.getSize(pintor).width, greaterThan(crop.width));
      }
    }
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'o movimento para em segundo plano e a escolha estática persiste',
    (t) async {
      t.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      addTearDown(
        t.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      SharedPreferences.setMockInitialValues({});
      await PreferenciaMovimentoMolduras.carregar();
      addTearDown(() async {
        SharedPreferences.setMockInitialValues({});
        await PreferenciaMovimentoMolduras.carregar();
      });
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      await t.pumpWidget(
        const AmbienteMolduras(
          child: MaterialApp(
            home: Center(
              child: MolduraPremium(
                id: 'paid_fogo',
                radius: 52,
                child: SizedBox(),
              ),
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 160));
      expect(t.binding.transientCallbackCount, greaterThan(0));

      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump(const Duration(milliseconds: 160));
      expect(t.binding.transientCallbackCount, 0);

      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump(const Duration(milliseconds: 160));
      expect(t.binding.transientCallbackCount, greaterThan(0));

      expect(await PreferenciaMovimentoMolduras.selecionar(false), isTrue);
      await t.pump();
      expect(t.binding.transientCallbackCount, 0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(PreferenciaMovimentoMolduras.chave), isFalse);
      await PreferenciaMovimentoMolduras.carregar();
      expect(PreferenciaMovimentoMolduras.atual.value, isFalse);
      expect(t.takeException(), isNull);
    },
  );
}
