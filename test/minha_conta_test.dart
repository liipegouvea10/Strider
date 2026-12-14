import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/configuracoes_conta.dart';
import 'package:strider/ui/minha_conta.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  testWidgets('Minha conta conserva confirmação de exclusão e saída', (
    t,
  ) async {
    var deleted = 0, loggedOut = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Scaffold(
          body: ListView(
            children: [
              ConfiguracoesConta(
                compacto: true,
                conectado: true,
                onExcluir: () async {
                  deleted++;
                },
                onSair: () {
                  loggedOut++;
                },
              ),
            ],
          ),
        ),
      ),
    );
    await t.scrollUntilVisible(find.text('Excluir conta'), 250);
    await t.tap(find.text('Excluir conta'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await t.tap(find.text('CANCELAR'));
    await t.pumpAndSettle();
    expect(deleted, 0);
    await t.tap(find.text('Excluir conta'));
    await t.pumpAndSettle();
    await t.tap(find.text('EXCLUIR'));
    await t.pumpAndSettle();
    expect(deleted, 1);
    await t.scrollUntilVisible(find.text('Sair da conta'), 180);
    await t.tap(find.text('Sair da conta'));
    expect(loggedOut, 1);
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'Tênis futuro não navega e o atalho existente continua acionável',
    (t) async {
      var calls = 0;
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: Scaffold(
            body: GrupoMinhaConta(
              titulo: 'MEUS ITENS',
              children: [
                const ItemMinhaConta(
                  titulo: 'Meus tênis',
                  icone: Icons.directions_run,
                  emBreve: true,
                ),
                ItemMinhaConta(
                  titulo: 'Inventário de molduras',
                  icone: Icons.filter_frames,
                  onTap: () {
                    calls++;
                  },
                ),
              ],
            ),
          ),
        ),
      );
      await t.tap(find.text('Meus tênis'));
      expect(calls, 0);
      await t.tap(find.text('Inventário de molduras'));
      expect(calls, 1);
      expect(find.text('Em breve'), findsOneWidget);
    },
  );
}
