import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/telas/tela_store.dart';
import 'package:strider/telas/tela_molduras.dart';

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
    },
  );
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
