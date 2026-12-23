import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/cores_strider.dart';
import 'package:strider/ui/strider_bottom_bar.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  testWidgets('Apenas a aba ativa e o botão de corrida recebem destaque', (
    t,
  ) async {
    var index = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: StatefulBuilder(
          builder: (context, update) => Scaffold(
            floatingActionButton: StriderBotaoCorrida(onPressed: () {}),
            bottomNavigationBar: StriderBottomBar(
              selectedIndex: index,
              onDestinationSelected: (next) => update(() => index = next),
            ),
          ),
        ),
      ),
    );
    Color? color(String label) => t.widget<Text>(find.text(label)).style?.color;
    expect(color('Início'), verdeStrider);
    expect(color('Duelos'), StriderUI.secondary);
    await t.tap(find.text('Duelos'));
    await t.pumpAndSettle();
    expect(color('Início'), StriderUI.secondary);
    expect(color('Duelos'), verdeStrider);
    final button = t.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(button.backgroundColor, verdeStrider);
    expect(button.foregroundColor, Colors.black);
  });

  test(
    'Tema mantém a base neutra e diferencia seleção de controle desativado',
    () {
      final theme = StriderUI.theme;
      expect(theme.colorScheme.onSurface, Colors.white);
      expect(theme.scaffoldBackgroundColor, const Color(0xFF080808));
      final trilho = theme.switchTheme.trackColor!;
      final controle = theme.switchTheme.thumbColor!;
      expect(trilho.resolve({WidgetState.selected}), verdeStrider);
      expect(trilho.resolve({}), StriderUI.surfaceRaised);
      expect(
        trilho.resolve({WidgetState.selected, WidgetState.disabled}),
        StriderUI.surfaceRaised,
      );
      expect(controle.resolve({WidgetState.selected}), StriderUI.bg);
      expect(controle.resolve({}), StriderUI.secondary);
      expect(controle.resolve({WidgetState.disabled}), Colors.white38);
      for (final color in [
        theme.checkboxTheme.fillColor!,
        theme.radioTheme.fillColor!,
      ]) {
        expect(color.resolve({WidgetState.selected}), verdeStrider);
        expect(color.resolve({}), isNull);
        expect(
          color.resolve({WidgetState.selected, WidgetState.disabled}),
          isNull,
        );
      }
    },
  );

  testWidgets('Iniciar corrida recebe o verde e ações comuns ficam brancas', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Scaffold(
          body: Column(
            children: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: verdeStrider),
                onPressed: () {},
                child: const Text('Iniciar corrida'),
              ),
              ElevatedButton(onPressed: () {}, child: const Text('Editar')),
            ],
          ),
        ),
      ),
    );
    List<Color> colors(int index) {
      final layer = find.descendant(
        of: find.byType(ElevatedButton).at(index),
        matching: find.byType(AnimatedContainer),
      );
      return (t.widget<AnimatedContainer>(layer.first).decoration!
              as BoxDecoration)
          .gradient!
          .colors;
    }

    expect(colors(0), contains(verdeStrider));
    expect(colors(1), StriderUI.primaryGradient.colors);
  });
}
