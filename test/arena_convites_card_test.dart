import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/convites_strider.dart';
import 'package:strider/ui/arena_convites_card.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  const id = '11111111-1111-4111-8111-111111111111';

  test('código de duelo e links existentes usam a mesma validação', () {
    expect(
      ConvitesStrider.interpretarCodigo(' $id ')?.toString(),
      'strider://duel/$id',
    );
    expect(
      ConvitesStrider.interpretarCodigo('strider://duel/$id')?.path,
      '/$id',
    );
    expect(
      ConvitesStrider.interpretarCodigo('https://outro.site/?duel=$id'),
      isNull,
    );
    expect(ConvitesStrider.interpretarCodigo(''), isNull);
    expect(ConvitesStrider.interpretarCodigo('123456'), isNull);
  });

  testWidgets('valida o convite antes de navegar e aceita envio pelo teclado', (
    tester,
  ) async {
    Uri? received;
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Scaffold(
          body: ArenaConvitesCard(
            onEntrar: (uri) => received = uri,
            onCompartilhar: (_) async {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('ENTRAR'));
    await tester.pump();
    expect(received, isNull);
    expect(
      find.text('Informe um código completo ou link válido do Strider.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField), ' $id ');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pump();
    expect(received?.toString(), 'strider://duel/$id');
  });

  testWidgets('card cabe em tela estreita e atalho chama compartilhamento', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var shares = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(22),
              children: [
                ArenaConvitesCard(
                  onEntrar: (_) {},
                  onCompartilhar: (_) async {
                    shares++;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Convidar Amigo via WhatsApp'));
    await tester.pumpAndSettle();
    expect(shares, 1);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('ENTRAR'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
