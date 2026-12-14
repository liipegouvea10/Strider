import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/convite_amigos_sheet.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  Future<void> abrir(
    WidgetTester t, {
    required Future<void> Function(BuildContext) share,
    required ValueChanged<Object?> result,
  }) async {
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Builder(
          builder: (context) => Scaffold(
            body: IconButton(
              tooltip: 'Adicionar amigos',
              icon: const Icon(Icons.person_add_alt_1_outlined),
              onPressed: () async {
                result(
                  await showModalBottomSheet<Object>(
                    context: context,
                    isScrollControlled: true,
                    showDragHandle: true,
                    builder: (_) => ConviteAmigosSheet(onCompartilhar: share),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await t.tap(find.byTooltip('Adicionar amigos'));
    await t.pumpAndSettle();
  }

  testWidgets('atalho compartilha e abre amigos sem manter o painel', (
    t,
  ) async {
    var shares = 0;
    Object? result;
    await abrir(
      t,
      share: (_) async => shares++,
      result: (value) => result = value,
    );
    expect(find.text('Entrar com código de convite'), findsNothing);
    await t.tap(find.text('Convidar via Link / WhatsApp'));
    await t.pumpAndSettle();
    expect(shares, 1);
    await t.tap(find.text('Encontrar corredores'));
    await t.pumpAndSettle();
    expect(result, 'amigos');
    expect(find.byType(ConviteAmigosSheet), findsNothing);
  });

  testWidgets(
    'painel cabe com teclado e texto ampliado e trata erro ao compartilhar',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.5),
                viewInsets: EdgeInsets.only(bottom: 220),
              ),
              child: ConviteAmigosSheet(
                onCompartilhar: (_) async => throw StateError('offline'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Convidar via Link / WhatsApp'));
      await t.pumpAndSettle();
      expect(
        find.text('Não foi possível compartilhar. Tente novamente.'),
        findsOneWidget,
      );
      await t.ensureVisible(find.text('Encontrar corredores'));
      expect(t.takeException(), isNull);
    },
  );
}
