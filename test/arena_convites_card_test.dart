import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/convites_strider.dart';
import 'package:strider/ui/arena_convites_card.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  test('convite de desafio abre o destino certo e valida o identificador', () {
    const id = '12345678-1234-1234-1234-123456789abc';
    final link = ConvitesStrider.linkDesafio(id);
    expect(link.scheme, 'https');
    expect(link.queryParameters['challenge'], id);
    expect(
      ConvitesStrider.interpretar(link.toString())?.toString(),
      'strider://challenge/$id',
    );
    expect(ConvitesStrider.interpretar('strider://challenge/invalido'), isNull);
    expect(
      ConvitesStrider.interpretar('https://outro.site/?challenge=$id'),
      isNull,
    );
  });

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

  testWidgets('card cabe em tela estreita e atalho chama compartilhamento', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final acoes = <String>[];
    expect(
      ConvitesStrider.interpretar(
        ConvitesStrider.linkDuelo(id).toString(),
      )?.path,
      '/$id',
    );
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
                  onConvidar: (_) async {
                    acoes.add('strider');
                  },
                  onGerarLink: (_) async {
                    acoes.add('link');
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byType(TextFormField), findsNothing);
    for (final label in ['Convidar no Strider', 'Gerar link de convite']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(acoes, ['strider', 'link']);
    expect(tester.takeException(), isNull);
  });
}
