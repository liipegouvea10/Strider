import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strider/ui/configuracoes_conta.dart';
import 'package:strider/ui/minha_conta.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  testWidgets(
    'preferências na Minha conta dão acesso a idioma e à escolha de voz',
    (t) async {
      SharedPreferences.setMockInitialValues({'strider_coach_voz': true});
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 720);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: PreferenciasMinhaConta(conectado: true),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('MINHAS PREFERÊNCIAS'), findsOneWidget);
      expect(find.text('Receber notificações no celular'), findsOneWidget);
      expect(find.text('Permissões do aplicativo'), findsOneWidget);
      final coach = find.widgetWithText(SwitchListTile, 'Coach de voz');
      expect(
        find.descendant(of: coach, matching: find.byType(BadgeRelevo)),
        findsOneWidget,
      );
      final switchTheme = Theme.of(t.element(coach)).switchTheme;
      expect(
        switchTheme.trackColor!.resolve({WidgetState.selected}),
        StriderUI.activeText,
      );
      expect(
        switchTheme.thumbColor!.resolve({WidgetState.selected}),
        StriderUI.bg,
      );
      expect(switchTheme.thumbColor!.resolve({}), StriderUI.secondary);
      expect(switchTheme.trackColor!.resolve({}), StriderUI.surfaceRaised);
      await t.tap(find.text('Coach de voz'));
      await t.pumpAndSettle();
      expect(
        (await SharedPreferences.getInstance()).getBool('strider_coach_voz'),
        isFalse,
      );
      await t.tap(find.text('Idioma'));
      await t.pumpAndSettle();
      expect(find.text('Escolha o idioma do Strider.'), findsOneWidget);
      await t.pump(const Duration(seconds: 12));
      expect(t.takeException(), isNull);
    },
  );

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
    final excluir = find.widgetWithText(ListTile, 'Excluir conta');
    expect(
      find.descendant(of: excluir, matching: find.byType(BadgeRelevo)),
      findsOneWidget,
    );
    expect(
      t.widget<Icon>(find.byIcon(Icons.delete_outline)).color,
      Colors.redAccent,
    );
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
