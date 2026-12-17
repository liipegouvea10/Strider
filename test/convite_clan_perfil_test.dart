import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/social/grupos_perfil.dart';
import 'package:strider/telas/tela_amigos.dart';
import 'package:strider/ui/strider_ui.dart';
import 'feed_amigos_test.dart' show FakeFeed;

class ConvitePerfilFake extends FakeFeed {
  bool joined = false, pending = false;
  int members = 3, sent = 0;
  final events = StreamController<void>.broadcast();
  @override
  Stream<void> observarRede() => events.stream;
  @override
  Stream<void> observarGrupos() => events.stream;
  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn == 'strider_managed_clans') {
      return {
        'items': [
          {
            'id': 'g',
            'name': 'Relâmpagos RJ',
            'members': members,
            'target_joined': joined,
            'invitation_pending': pending,
          },
        ],
      };
    }
    return super.pagina(fn, params);
  }

  @override
  Future<dynamic> chamar(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn == 'strider_invite_connection') {
      sent++;
      pending = true;
      events.add(null);
    }
    return null;
  }
}

Widget screen(ConvitePerfilFake s) => MaterialApp(
  theme: StriderUI.theme,
  home: Scaffold(
    body: ConviteClanPerfil(id: 'a', nome: 'Ana', service: s),
  ),
);

void main() {
  testWidgets('rede abre perfil, duelo e convite pelo menu do corredor', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 800);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    final s = ConvitePerfilFake();
    addTearDown(s.events.close);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaAmigos(service: s, escopo: 'following'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Convidar para Clã'), findsNothing);

    await t.tap(find.text('Ana'));
    await t.pumpAndSettle();
    expect(find.text('Perfil do corredor'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();

    await t.tap(find.byTooltip('Ações de Ana'));
    await t.pumpAndSettle();
    await t.tap(find.text('Desafiar para Duelo'));
    await t.pumpAndSettle();
    expect(find.text('Desafiar Ana'), findsOneWidget);
    Navigator.of(t.element(find.text('Desafiar Ana'))).pop();
    await t.pumpAndSettle();

    await t.tap(find.byTooltip('Ações de Ana'));
    await t.pumpAndSettle();
    await t.tap(find.text('Convidar para Clã'));
    await t.pumpAndSettle();
    await t.tap(find.text('Convidar'));
    await t.pumpAndSettle();
    expect(s.sent, 1);
    expect(find.text('✓ Convite Enviado'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('member cannot be invited again', (t) async {
    final s = ConvitePerfilFake()..joined = true;
    addTearDown(s.events.close);
    await t.pumpWidget(screen(s));
    await t.pumpAndSettle();
    expect(find.text('Membro do seu clã'), findsOneWidget);
    expect(
      t.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNull,
    );
    expect(s.sent, 0);
  });
  testWidgets('pending invitation survives reopening the profile', (t) async {
    final s = ConvitePerfilFake();
    addTearDown(s.events.close);
    await t.pumpWidget(screen(s));
    await t.pumpAndSettle();
    await t.tap(find.text('Convidar para Clã'));
    await t.pumpAndSettle();
    await t.tap(find.text('Convidar'));
    await t.pumpAndSettle();
    expect(s.sent, 1);
    expect(find.text('✓ Convite Enviado'), findsOneWidget);
    // Dismiss the chooser and ensure its parent re-reads the stored state.
    Navigator.of(t.element(find.text('Convidar Ana para Clã'))).pop();
    await t.pumpAndSettle();
    expect(find.text('Convite enviado'), findsOneWidget);
    expect(
      t.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNull,
    );
    await t.pumpWidget(const SizedBox());
    await t.pump();
    await t.pumpWidget(screen(s));
    await t.pumpAndSettle();
    expect(find.text('Convite enviado'), findsOneWidget);
    expect(s.sent, 1);
  });
  testWidgets(
    'membership and declined invitation refresh while profile is open',
    (t) async {
      final s = ConvitePerfilFake()..pending = true;
      addTearDown(s.events.close);
      await t.pumpWidget(screen(s));
      await t.pumpAndSettle();
      s.pending = false;
      s.events.add(null);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      expect(find.text('Convidar para Clã'), findsOneWidget);
      expect(
        t.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
        isNotNull,
      );
      s.joined = true;
      s.events.add(null);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      expect(find.text('Membro do seu clã'), findsOneWidget);
      expect(s.sent, 0);
    },
  );
  testWidgets('full clan keeps capacity protection', (t) async {
    final s = ConvitePerfilFake()..members = 20;
    addTearDown(s.events.close);
    await t.pumpWidget(screen(s));
    await t.pumpAndSettle();
    expect(find.text('Grupo Lotado (Sem Vagas)'), findsOneWidget);
    expect(
      t.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNull,
    );
    expect(s.sent, 0);
  });
}
