import 'package:strider/ui/botao_seguir.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/duelos_controles.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/telas/telas_social.dart';

void main() {
  testWidgets(
    'filtros permanecem horizontais com texto ampliado e selecionam',
    (t) async {
      t.view.physicalSize = const Size(320, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      var selected = 'open';
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: Scaffold(
              body: StatefulBuilder(
                builder: (_, set) => FiltrosDuelos(
                  valor: selected,
                  onChanged: (value) => set(() => selected = value),
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        t.getTopLeft(find.text('Vagas abertas')).dy,
        t.getTopLeft(find.text('Meus duelos')).dy,
      );
      await t.ensureVisible(find.text('Todos'));
      await t.pumpAndSettle();
      await t.tap(find.text('Todos'));
      await t.pump();
      expect(selected, 'all');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('amizade distingue solicitações, amigos e convite recebido', (
    t,
  ) async {
    var calls = 0;
    for (final relation in ['none', 'following']) {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BotaoAmizadeDuelo(
              relacao: relation,
              ocupado: false,
              onPressed: () => calls++,
            ),
          ),
        ),
      );
      final button = t.widget<BotaoSeguir>(find.byType(BotaoSeguir));
      expect(button.onTap != null, true);
      if (button.onTap != null) await t.tap(find.byType(BotaoSeguir));
    }
    expect(calls, 2);
  });

  testWidgets('criação contém somente duração e competição amistosa', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: const TelaCriarDuelo(clans: []),
      ),
    );
    expect(find.text('MOEDAS VIRTUAIS EM JOGO'), findsNothing);
    expect(find.byType(ChoiceChip), findsNWidgets(4));
    await t.tap(find.text('Semanal'));
    await t.pump();
    expect(
      t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Semanal')).selected,
      isTrue,
    );
    expect(t.takeException(), isNull);
  });
}
