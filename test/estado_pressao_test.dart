import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/feedback_strider.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  testWidgets(
    'Botão neutro mostra brilho somente durante pressão e limpa ao cancelar',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: Scaffold(
            body: BotaoRelevo(
              onTap: () => calls++,
              child: const Text('Editar perfil'),
            ),
          ),
        ),
      );
      final containers = find.descendant(
        of: find.byType(ToqueStrider),
        matching: find.byType(AnimatedContainer),
      );
      BoxDecoration decoracao() =>
          tester.widget<AnimatedContainer>(containers.first).decoration!
              as BoxDecoration;
      expect(decoracao().color, Colors.transparent);
      final down = await tester.startGesture(
        tester.getCenter(find.text('Editar perfil')),
      );
      await tester.pump(const Duration(milliseconds: 160));
      expect(decoracao().color, isNot(Colors.transparent));
      await down.up();
      await tester.pumpAndSettle();
      expect(decoracao().color, Colors.transparent);
      expect(calls, 1);
      final cancelled = await tester.startGesture(
        tester.getCenter(find.text('Editar perfil')),
      );
      await tester.pump(const Duration(milliseconds: 160));
      await cancelled.cancel();
      await tester.pumpAndSettle();
      expect(decoracao().color, Colors.transparent);
      expect(calls, 1);
    },
  );

  testWidgets(
    'Ações principais e secundárias restauram seu acabamento após toque',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: false);
      addTearDown(() {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
      });
      for (final button in [
        FilledButton(onPressed: () {}, child: const Text('Ação')),
        OutlinedButton(onPressed: () {}, child: const Text('Ação')),
        ElevatedButton(onPressed: () {}, child: const Text('Ação')),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: StriderUI.theme,
            home: Scaffold(body: Center(child: button)),
          ),
        );
        final surface = find.descendant(
          of: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          matching: find.byType(AnimatedContainer),
        );
        List<Color> cores() =>
            (tester.widget<AnimatedContainer>(surface.first).decoration!
                    as BoxDecoration)
                .gradient!
                .colors;
        final scale = find.ancestor(
          of: surface.first,
          matching: find.byType(AnimatedScale),
        );
        final idle = List<Color>.from(cores());
        final idleWidth = tester.getRect(surface.first).width;
        expect(tester.widget<AnimatedScale>(scale).scale, 1);
        expect(
          idle,
          button is OutlinedButton
              ? StriderUI.cardGradient.colors
              : StriderUI.primaryGradient.colors,
        );
        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Ação')),
        );
        await tester.pump(const Duration(milliseconds: 160));
        expect(cores(), isNot(idle));
        expect(tester.widget<AnimatedScale>(scale).scale, lessThan(1));
        await tester.pumpAndSettle();
        expect(tester.getRect(surface.first).width, lessThan(idleWidth));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(cores(), idle);
        expect(tester.getRect(surface.first).width, idleWidth);
      }
    },
  );

  testWidgets(
    'ação destrutiva continua vermelha e ação desativada não dispara',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: Scaffold(
            body: Column(
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => calls++,
                  child: const Text('Excluir'),
                ),
                const FilledButton(
                  onPressed: null,
                  child: Text('Aguardar GPS'),
                ),
              ],
            ),
          ),
        ),
      );
      final surface = find.descendant(
        of: find.widgetWithText(FilledButton, 'Excluir'),
        matching: find.byType(AnimatedContainer),
      );
      final decoration =
          tester.widget<AnimatedContainer>(surface.first).decoration!
              as BoxDecoration;
      expect(decoration.gradient!.colors.any((c) => c.r > c.g * 1.1), isTrue);
      await tester.tap(find.text('Aguardar GPS'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Aguardar GPS'),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets('Botão desativado não acende e aba selecionada conserva estado', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: const Scaffold(
          body: Column(
            children: [
              BotaoRelevo(onTap: null, child: Text('Compartilhar perfil')),
              BotaoRelevo(ativo: true, onTap: null, child: Text('Progresso')),
            ],
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Compartilhar perfil')),
    );
    await tester.pump(const Duration(milliseconds: 160));
    final touch = find.descendant(
      of: find.byType(ToqueStrider).first,
      matching: find.byType(AnimatedContainer),
    );
    expect(
      (tester.widget<AnimatedContainer>(touch).decoration! as BoxDecoration)
          .color,
      Colors.transparent,
    );
    await gesture.up();
    expect(
      tester.widget<BotaoRelevo>(find.byType(BotaoRelevo).last).ativo,
      isTrue,
    );
  });
}
