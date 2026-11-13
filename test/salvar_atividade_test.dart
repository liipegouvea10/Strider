import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/telas/tela_salvar_atividade.dart';

void main() {
  testWidgets(
    'salvamento privado inclui notas e esforço sem publicar por padrão',
    (tester) async {
      tester.view.physicalSize = const Size(430, 2100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Map<String, dynamic>? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: TelaSalvarAtividade(
            rota: const [],
            km: 5,
            segundos: 1500,
            salvar: (d) async {
              saved = d;
            },
          ),
        ),
      );
      await tester.enterText(find.byType(TextField).at(0), 'Treino épico');
      await tester.enterText(find.byType(TextField).at(2), 'Nota só minha');
      await tester.tap(find.text('Épico'));
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Salvar Atividade'));
      await tester.pump();
      expect(saved?['title'], 'Treino épico');
      expect(saved?['private_notes'], 'Nota só minha');
      expect(saved?['effort'], 'Épico');
      expect(saved?['visibility'], 'private');
      expect(saved?['muted'], true);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('tela estreita permite retomar e não salva automaticamente', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => Navigator.push(
              ctx,
              MaterialPageRoute<void>(
                builder: (_) => TelaSalvarAtividade(
                  rota: const [],
                  km: 1,
                  segundos: 400,
                  salvar: (_) async {
                    calls++;
                  },
                ),
              ),
            ),
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Retomar'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.text('Abrir'), findsOneWidget);
  });
}
