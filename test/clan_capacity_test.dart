import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/telas/tela_amigos.dart';
import 'package:strider/ui/lotacao_clan.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/servico_social.dart';
import 'feed_amigos_test.dart' show FakeFeed;

class ClanConviteFake extends FakeFeed {
  int members = 20;
  final events = StreamController<void>.broadcast();
  final invites = <String>[];
  @override
  Stream<void> observarClan(String id) => events.stream;
  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn == 'strider_clan_invite_state') {
      return {
        'items': invites.map((id) => {'id': id, 'status': 'pending'}).toList(),
        'members': [],
      };
    }
    if (fn == 'strider_clan_capacity') {
      return {
        'members': members,
        'capacity': 20,
        'full': members >= 20,
        'joined': true,
        'can_manage': true,
      };
    }
    return super.pagina(fn, params);
  }

  @override
  Future<dynamic> chamar(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn == 'strider_invite_connection') invites.add(params['p_recipient']);
    return null;
  }
}

void main() {
  test(
    'lotação inclui o líder e bloqueia 20/20, excedentes e estado desconhecido',
    () {
      expect(LotacaoClan.fromMap({'members': 19}).podeEntrar, isTrue);
      expect(LotacaoClan.fromMap({'members': 20}).podeEntrar, isFalse);
      expect(LotacaoClan.fromMap({'members': 21}).podeEntrar, isFalse);
      expect(LotacaoClan.fromMap({}).podeEntrar, isFalse);
      expect(
        LotacaoClan.fromMap({'members': 20}).texto,
        '20/20 • Grupo Lotado',
      );
      expect(ServicoSocial.erro(StateError('Clan full')), avisoClanLotado);
    },
  );
  testWidgets('seletor lotado mantém corredores visíveis e desativa convites', (
    t,
  ) async {
    final s = ClanConviteFake();
    addTearDown(s.events.close);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaAmigos(
          service: s,
          tipoConvite: 'clan',
          alvoConvite: 'clan-1',
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('20/20 • Grupo Lotado'), findsOneWidget);
    expect(find.text(avisoClanLotado), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    for (final button in t.widgetList<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Convidar'),
    )) {
      expect(button.onPressed, isNull);
    }
    expect(s.invites, isEmpty);
  });
  testWidgets(
    'última vaga ocupada entre carregamento e toque não envia convite',
    (t) async {
      final s = ClanConviteFake()..members = 19;
      addTearDown(s.events.close);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaAmigos(
            service: s,
            tipoConvite: 'clan',
            alvoConvite: 'clan-1',
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('19/20 membros'), findsOneWidget);
      s.members = 20;
      await t.tap(find.text('Convidar').first);
      await t.pumpAndSettle();
      expect(find.text(avisoClanLotado), findsOneWidget);
      expect(s.invites, isEmpty);
    },
  );
  testWidgets(
    'saída de integrante reabre convite após atualização do servidor',
    (t) async {
      final s = ClanConviteFake();
      addTearDown(s.events.close);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaAmigos(
            service: s,
            tipoConvite: 'clan',
            alvoConvite: 'clan-1',
          ),
        ),
      );
      await t.pumpAndSettle();
      s.members = 19;
      s.events.add(null);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      expect(find.text('19/20 membros'), findsOneWidget);
      expect(find.text(avisoClanLotado), findsNothing);
      await t.tap(find.text('Convidar').first);
      await t.pumpAndSettle();
      expect(s.invites, ['a']);
    },
  );
}
