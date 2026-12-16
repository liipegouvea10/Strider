import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strider/telas/tela_store.dart';
import 'package:strider/telas/tela_molduras.dart';
import 'package:strider/ui/moldura_premium.dart';

void main() {
  testWidgets(
    'loja apresenta somente produtos; inventario continua no perfil',
    (t) async {
      var planilhas = 0;
      await t.pumpWidget(
        MaterialApp(home: TelaStore(onPlanilhas: () => planilhas++)),
      );
      for (final label in [
        'Planos',
        'PRO 1 • PRO 2',
        'Pacote de Molduras',
        'Planilhas Strider',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Molduras de Conquista'), findsNothing);
      expect(find.text('Inventário de molduras'), findsNothing);
      await t.tap(find.text('Planilhas Strider'));
      expect(planilhas, 1);
      await t.tap(find.text('Pacote de Molduras'));
      await t.pumpAndSettle();
      expect(find.textContaining(r'R$ 6,90'), findsOneWidget);
      await t.ensureVisible(find.text('Fogo dourado'));
      await t.tap(find.text('Fogo dourado'));
      await t.pumpAndSettle();
      final previa = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(MolduraPremium),
      );
      expect(t.widget<MolduraPremium>(previa).id, 'paid_fogo');
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('o inventário permite manter as molduras estáticas', (t) async {
    SharedPreferences.setMockInitialValues({});
    await PreferenciaMovimentoMolduras.carregar();
    addTearDown(() async {
      SharedPreferences.setMockInitialValues({});
      await PreferenciaMovimentoMolduras.carregar();
    });
    t.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    addTearDown(
      t.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await t.pumpWidget(
      const MaterialApp(home: TelaMolduras(somenteInventario: true)),
    );
    await t.pumpAndSettle();
    expect(find.text('Em movimento'), findsOneWidget);
    await t.tap(find.byType(SwitchListTile));
    await t.pumpAndSettle();
    expect(find.text('Estáticas'), findsOneWidget);
    expect(PreferenciaMovimentoMolduras.atual.value, isFalse);
  });

  test(
    'inventario mostra apenas molduras liberadas e loja somente o pacote',
    () {
      final semPacote = moldurasDaTela(
        inventario: true,
        exclusivas: false,
        km: 10,
        pacote: false,
      ).toList();
      expect(semPacote.map((m) => m.id), ['Padrao', '5km', '10km']);
      final comPacote = moldurasDaTela(
        inventario: true,
        exclusivas: false,
        km: 0,
        pacote: true,
      ).toList();
      expect(comPacote.where((m) => m.exclusiva), hasLength(6));
      expect(
        moldurasDaTela(
          inventario: false,
          exclusivas: true,
          km: 1000,
          pacote: false,
        ).every((m) => m.exclusiva),
        isTrue,
      );
    },
  );
}
