import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/configuracoes_conta.dart';
import 'package:strider/ui/strider_ui.dart';

Widget app(Future<void> Function() excluir, {bool conectado = true}) =>
    MaterialApp(
      theme: StriderUI.theme,
      home: Scaffold(
        body: SingleChildScrollView(
          child: ConfiguracoesConta(conectado: conectado, onExcluir: excluir),
        ),
      ),
    );

void main() {
  testWidgets('cancelar não exclui e confirmar envia somente uma solicitação', (
    tester,
  ) async {
    var calls = 0;
    final completer = Completer<void>();
    await tester.pumpWidget(
      app(() {
        calls++;
        return completer.future;
      }),
    );
    final delete = find.text('Excluir Minha Conta Permanentemente');
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Tem certeza que deseja excluir sua conta? Esta ação é irreversível e todos os seus dados, moedas e histórico serão perdidos.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('CANCELAR'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.text('EXCLUIR'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(calls, 1);
    expect(find.text('Excluindo conta…'), findsOneWidget);
    await tester.tap(find.text('Excluindo conta…'));
    expect(calls, 1);
    completer.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'privacidade abre texto legível e visitante não pode excluir conta',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        app(() async {
          calls++;
        }, conectado: false),
      );
      await tester.tap(find.text('Excluir Minha Conta Permanentemente'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(calls, 0);
      await tester.tap(find.text('Política de Privacidade'));
      await tester.pumpAndSettle();
      expect(find.textContaining('liipegouvea10@gmail.com'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('falha na exclusão mostra erro e permite nova tentativa', (
    tester,
  ) async {
    await tester.pumpWidget(app(() async => throw StateError('offline')));
    await tester.tap(find.text('Excluir Minha Conta Permanentemente'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('EXCLUIR'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Não foi possível concluir a exclusão. Verifique sua conexão e tente novamente.',
      ),
      findsOneWidget,
    );
    expect(find.text('Excluir Minha Conta Permanentemente'), findsOneWidget);
  });
}
