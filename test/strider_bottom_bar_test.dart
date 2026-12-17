import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/strider_bottom_bar.dart';
import 'package:strider/ui/strider_ui.dart';

Widget _app({double textScale = 1, bool reduzirMovimento = false}) =>
    MaterialApp(
      theme: StriderUI.theme,
      home: MediaQuery(
        data: MediaQueryData(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: reduzirMovimento,
          padding: const EdgeInsets.only(bottom: 24),
        ),
        child: const _Harness(),
      ),
    );

class _Harness extends StatefulWidget {
  const _Harness();
  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  int index = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Text('Conteúdo $index'),
    floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    floatingActionButton: StriderBotaoCorrida(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Gravador GPS')),
        ),
      ),
    ),
    bottomNavigationBar: StriderBottomBar(
      selectedIndex: index,
      onDestinationSelected: (value) => setState(() => index = value),
    ),
  );
}

void main() {
  testWidgets('seis abas continuam acessíveis e FAB abre atividade', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    for (final entry in [
      'Início',
      'Feed',
      'Duelos',
      'Ranking',
      'Clãs',
      'Perfil',
    ].asMap().entries) {
      await tester.tap(find.text(entry.value));
      await tester.pumpAndSettle();
      expect(find.text('Conteúdo ${entry.key}'), findsOneWidget);
    }
    await tester.tap(find.byTooltip('Iniciar atividade GPS'));
    await tester.pumpAndSettle();
    expect(find.text('Gravador GPS'), findsOneWidget);
    Navigator.of(tester.element(find.text('Gravador GPS'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Conteúdo 5'), findsOneWidget);
  });

  testWidgets('contorno neutro troca de aba sem preencher o fundo', (
    tester,
  ) async {
    final dispatcher = tester.platformDispatcher;
    final acessibilidade = dispatcher.accessibilityFeatures;
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: false,
    );
    addTearDown(
      () => dispatcher.accessibilityFeaturesTestValue = acessibilidade,
    );
    await tester.pumpWidget(_app());

    Finder contorno(String aba) => find.descendant(
      of: find.byTooltip(aba),
      matching: find.byType(AnimatedContainer),
    );
    Color cor(String aba) {
      final widget = tester.widget<AnimatedContainer>(contorno(aba));
      final caixa = widget.decoration! as BoxDecoration;
      expect(caixa.color, isNull);
      return (caixa.border! as Border).top.color;
    }

    expect(cor('Início'), const Color(0x38E0E0E0));
    expect(cor('Feed').a, 0);
    await tester.tap(find.text('Feed'));
    await tester.pumpAndSettle();
    expect(cor('Início').a, 0);
    expect(cor('Feed'), const Color(0x38E0E0E0));
    expect(
      tester.widget<AnimatedContainer>(contorno('Feed')).duration,
      const Duration(milliseconds: 160),
    );

    await tester.pumpWidget(_app(reduzirMovimento: true));
    expect(
      tester.widget<AnimatedContainer>(contorno('Feed')).duration,
      Duration.zero,
    );
  });

  testWidgets('FAB fica entre três destinos de cada lado em tela pequena', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(textScale: 2));
    await tester.pumpAndSettle();
    final fab = tester.getRect(find.byType(FloatingActionButton));
    final bar = tester.getRect(find.byType(BottomAppBar));
    expect(fab.center.dx, closeTo(160, .1));
    expect(fab.top, lessThan(bar.top));
    expect(fab.bottom, greaterThan(bar.top));
    for (final label in ['Início', 'Feed', 'Duelos']) {
      expect(tester.getRect(find.text(label)).right, lessThan(fab.left));
    }
    for (final label in ['Ranking', 'Clãs', 'Perfil']) {
      expect(tester.getRect(find.text(label)).left, greaterThan(fab.right));
    }
    expect(tester.takeException(), isNull);
  });
}
