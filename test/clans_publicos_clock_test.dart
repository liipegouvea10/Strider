import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/cronometro_duelo.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/social/grupos_perfil.dart';
import 'package:strider/telas/telas_social.dart';
import 'package:strider/telas/tela_explorar_clas.dart';
import 'package:strider/telas/tela_amigos.dart';
import 'feed_amigos_test.dart' show FakeFeed;
import 'clan_capacity_test.dart' show ClanConviteFake;

class GrupoFake extends FakeFeed {
  bool leader = false, requested = false;
  int members = 3;
  final events = StreamController<void>.broadcast();
  final actionsClan = <String>[];
  bool reviewed = false;
  final buscas = <Map<String, dynamic>>[];
  @override
  String get owner => leader ? 'leader' : 'me';
  @override
  Stream<void> observarClan(String id) => events.stream;
  @override
  Stream<void> observarGrupos() => events.stream;
  Map<String, dynamic> get group => {
    'id': 'g',
    'name': 'Relâmpagos RJ',
    'owner_id': 'leader',
    'owner_name': 'Líder',
    'frame': 'Neon',
    'members': members,
    'city': 'Rio de Janeiro',
    'neighborhood': 'Leblon',
    'description': 'Treinos na orla',
    'joined': leader,
    'can_manage': leader,
    'km_total': 9.2,
    'duel_wins': 2,
    'request_status': requested ? 'pending' : null,
    'invite_pending': false,
  };
  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn == 'strider_explore_clans') {
      buscas.add(params);
      return {
        'items': [group],
      };
    }
    if (fn == 'strider_public_clan') return group;
    if (fn == 'strider_clan_stats') {
      return {
        'km_total': 9.2,
        'runs': 3,
        'seconds': 2700,
        'pace': 2700 / 9.2,
        'best_pace': 250,
        'km_per_run': 9.2 / 3,
        'km_per_member': 9.2 / members,
      };
    }
    if (fn == 'strider_profile_clans') {
      return {
        'items': [group],
      };
    }
    if (fn == 'strider_clan_management' || fn == 'strider_clan_center') {
      return {
        'can_review': leader,
        'events': [],
        'requests': reviewed
            ? []
            : [
                {
                  'id': 'r',
                  'user_id': 'b',
                  'name': 'Bia',
                  'avatar': '🏃',
                  'status': 'pending',
                },
              ],
        'invites': [
          {
            'recipient': 'a',
            'name': 'Ana',
            'avatar': '🏃',
            'status': 'pending',
          },
          {
            'recipient': 'b',
            'name': 'Bia',
            'avatar': '🏃',
            'status': 'accepted',
          },
          {
            'recipient': 'c',
            'name': 'Caio',
            'avatar': '🏃',
            'status': 'declined',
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
    if (fn == 'strider_clan_ranking') {
      return [
        {
          'user_id': 'a',
          'name': 'Ana',
          'avatar': '🏃',
          'frame': 'km_5',
          'role': 'owner',
          'rank': 'Aspirante',
          'km': 9.2,
          'runs': 2,
          'seconds': 2400,
          'pace': 260,
          'prestige': 0,
        },
      ];
    }
    actionsClan.add(fn);
    if (fn == 'strider_request_clan') requested = true;
    if (fn == 'strider_review_clan_request') {
      reviewed = true;
      members++;
    }
    return null;
  }
}

void main() {
  testWidgets(
    'Explorar clãs consulta a região e abre a ficha para solicitar entrada',
    (t) async {
      final s = GrupoFake();
      addTearDown(s.events.close);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaExplorarClas(service: s),
        ),
      );
      await t.pumpAndSettle();
      expect(s.buscas.single['p_scope'], 'all');
      expect(
        find.text('Leblon, Rio de Janeiro · 3 integrantes'),
        findsOneWidget,
      );

      await t.enterText(find.byType(TextField), 'Relâmpagos');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pumpAndSettle();
      await t.tap(find.text('De quem sigo'));
      await t.pumpAndSettle();
      expect(s.buscas.last['p_search'], 'Relâmpagos');
      expect(s.buscas.last['p_scope'], 'following');

      await t.tap(find.text('Ordenar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Mais próximos'));
      await t.pumpAndSettle();
      final campos = find.byType(TextFormField);
      await t.enterText(campos.at(0), 'Rio de Janeiro');
      await t.enterText(campos.at(1), 'Leblon');
      await t.tap(find.text('Aplicar'));
      await t.pumpAndSettle();
      expect(s.buscas.last['p_sort'], 'nearby');
      expect(s.buscas.last['p_city'], 'Rio de Janeiro');
      expect(s.buscas.last['p_neighborhood'], 'Leblon');

      await t.tap(find.text('Relâmpagos RJ'));
      await t.pumpAndSettle();
      expect(find.byType(TelaClan), findsOneWidget);
      expect(find.text('Treinos na orla'), findsOneWidget);
      final solicitar = find.text('Solicitar Entrada');
      await t.ensureVisible(solicitar);
      await t.tap(solicitar);
      await t.pumpAndSettle();
      expect(find.text('✓ Solicitação Enviada'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  test('cronômetro formata dias, últimas 24h e não fica negativo', () {
    expect(
      textoTempoDuelo(
        const Duration(days: 1, hours: 18, minutes: 42, seconds: 15),
      ),
      '01d 18h 42m 15s',
    );
    expect(
      textoTempoDuelo(const Duration(hours: 18, minutes: 42, seconds: 15)),
      '18:42:15',
    );
    expect(textoTempoDuelo(const Duration(seconds: -1)), '00:00:00');
  });
  testWidgets(
    'cronômetro atualiza a cada segundo e solicita apuração uma vez',
    (t) async {
      var now = DateTime.utc(2026, 11, 29, 12);
      var calls = 0;
      final start = now;
      await t.pumpWidget(
        MaterialApp(
          home: CronometroDuelo(
            status: 'active',
            endsAt: start.add(const Duration(seconds: 3)).toIso8601String(),
            serverNow: start.toIso8601String(),
            now: () => now,
            onExpired: () => calls++,
          ),
        ),
      );
      expect(find.text('00:00:03'), findsOneWidget);
      now = now.add(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('00:00:02'), findsOneWidget);
      now = now.add(const Duration(seconds: 2));
      await t.pump(const Duration(seconds: 2));
      expect(find.text('00:00:00'), findsOneWidget);
      expect(find.text('ENCERRADO / APURANDO RESULTADO'), findsOneWidget);
      expect(calls, 1);
      await t.pump(const Duration(seconds: 4));
      expect(calls, 1);
    },
  );
  testWidgets('duelo aberto aguarda aceite sem iniciar contagem', (t) async {
    var calls = 0;
    await t.pumpWidget(
      MaterialApp(
        home: CronometroDuelo(
          status: 'open',
          endsAt: DateTime.now()
              .subtract(const Duration(seconds: 1))
              .toIso8601String(),
          onExpired: () => calls++,
        ),
      ),
    );
    await t.pump(const Duration(seconds: 3));
    expect(find.textContaining('Aguardando aceite'), findsOneWidget);
    expect(calls, 0);
  });
  testWidgets('perfil mostra card do clã sem substituir outras informações', (
    t,
  ) async {
    final s = GrupoFake();
    addTearDown(s.events.close);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Scaffold(
          body: Column(
            children: [
              const Text('Contadores existentes'),
              GruposPerfil(user: 'a', service: s),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Contadores existentes'), findsOneWidget);
    expect(find.text('Clã: Relâmpagos RJ • 3/20'), findsOneWidget);
    await t.tap(find.text('Clã: Relâmpagos RJ • 3/20'));
    await t.pumpAndSettle();
    expect(find.text('Solicitar Entrada'), findsOneWidget);
    expect(find.text('Sair do Clã'), findsNothing);
  });
  testWidgets('visitante solicita entrada e estado persiste após reabrir', (
    t,
  ) async {
    final s = GrupoFake();
    addTearDown(s.events.close);
    Future<void> open() async {
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaClan(clan: Map.from(s.group), service: s),
        ),
      );
      await t.pumpAndSettle();
    }

    await open();
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    expect(find.textContaining('Solicitações Recebidas'), findsNothing);
    await t.tap(find.text('Solicitar Entrada'));
    await t.pumpAndSettle();
    expect(s.actionsClan, ['strider_request_clan']);
    expect(find.text('✓ Solicitação Enviada'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open();
    expect(find.text('✓ Solicitação Enviada'), findsOneWidget);
    expect(
      t
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, '✓ Solicitação Enviada'),
          )
          .onPressed,
      isNull,
    );
  });
  testWidgets('grupo lotado continua público mas não aceita solicitação', (
    t,
  ) async {
    final s = GrupoFake()..members = 20;
    addTearDown(s.events.close);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaClan(clan: Map.from(s.group), service: s),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Grupo Lotado (Sem Vagas)'), findsOneWidget);
    expect(
      t
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Grupo Lotado (Sem Vagas)'),
          )
          .onPressed,
      isNull,
    );
    await t.scrollUntilVisible(
      find.text('Ana'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Aspirante'), findsOneWidget);
    expect(find.text('Sair do Clã'), findsNothing);
  });
  testWidgets('líder vê gestão separada e pode aprovar pedido', (t) async {
    final s = GrupoFake()..leader = true;
    addTearDown(s.events.close);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaClan(clan: Map.from(s.group), service: s),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Aceitar'), findsNothing);
    await t.tap(find.byTooltip('Central do Clã'));
    await t.pumpAndSettle();
    await t.tap(find.text('Solicitações Recebidas'));
    await t.pumpAndSettle();
    await t.tap(find.text('Aceitar'));
    await t.pumpAndSettle();
    expect(s.actionsClan, ['strider_review_clan_request']);
    await t.tap(find.text('Convites Enviados'));
    await t.pumpAndSettle();
    expect(find.text('Convites Enviados'), findsOneWidget);
    expect(find.text('Aguardando resposta'), findsOneWidget);
    expect(find.text('Aceito (Entrou no clã)'), findsOneWidget);
  });
  testWidgets('convite enviado permanece marcado ao sair e reabrir a lista', (
    t,
  ) async {
    final s = ClanConviteFake()..members = 19;
    addTearDown(s.events.close);
    Future<void> open() async {
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaAmigos(service: s, tipoConvite: 'clan', alvoConvite: 'g'),
        ),
      );
      await t.pumpAndSettle();
    }

    await open();
    await t.tap(find.text('Convidar').first);
    await t.pumpAndSettle();
    expect(find.text('✓ Convite Enviado'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open();
    expect(find.text('✓ Convite Enviado'), findsOneWidget);
    expect(
      t
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, '✓ Convite Enviado'),
          )
          .onPressed,
      isNull,
    );
  });
}
