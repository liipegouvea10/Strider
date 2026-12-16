import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strider/servico_feed.dart';
import 'package:strider/social/servico_notificacoes.dart';
import 'package:strider/social/tela_notificacoes.dart';
import 'package:strider/social/duelo_deslizavel.dart';
import 'package:strider/social/desafiar_corredor.dart';
import 'package:strider/telas/hierarquia_patentes.dart';
import 'package:strider/modelos/progressao_corrida.dart';
import 'package:strider/ui/strider_ui.dart';

class RedeFake implements ServicoFeed {
  final chamadas = <String>[];
  @override
  String get owner => 'eu';
  @override
  Future<dynamic> chamar(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    chamadas.add(fn);
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class NotificacoesFake implements ServicoNotificacoes {
  @override
  final RedeFake rede = RedeFake();
  String filtro = '';
  int leituras = 0;
  @override
  Stream<void> observar() => const Stream.empty();
  @override
  Future<void> ler({String? id, DateTime? antes}) async {
    leituras++;
  }

  @override
  Future<Map<String, dynamic>> listar({
    String filtro = 'all',
    int offset = 0,
  }) async {
    this.filtro = filtro;
    return {
      'items': [
        if (filtro != 'social')
          {
            'id': 'convite',
            'actor': 'outro',
            'name': 'Ana',
            'avatar': '🏃',
            'kind': 'duel_invite',
            'duel_id': 'duelo',
            'created_at': DateTime.now().toIso8601String(),
            'read_at': null,
            'duel_status': rede.chamadas.contains('strider_decline_duel')
                ? 'cancelled'
                : 'open',
            'invitation_status': 'pending',
          },
      ],
      'unread': 1,
    };
  }
}

void main() {
  test('Mensagens e tempo relativo usam os dados reais dos eventos', () {
    expect(
      mensagemNotificacao({'kind': 'run', 'name': 'Ana', 'km': 5.25}),
      contains('5,25 km'),
    );
    expect(
      mensagemNotificacao({'kind': 'follow', 'name': 'Ana'}),
      '@Ana começou a seguir você.',
    );
    expect(
      tempoNotificacao(
        '2026-11-26T12:00:00Z',
        agora: DateTime.parse('2026-11-26T12:15:00Z'),
      ),
      'há 15 min',
    );
    expect(podeOcultarDuelo({'status': 'active'}), false);
    expect(podeOcultarDuelo({'status': 'finished'}), true);
    expect(podeOcultarDuelo({'status': 'draw'}), true);
    expect(podeOcultarDuelo({'status': 'open', 'opponent_id': null}), true);
    expect(podeOcultarDuelo({'status': 'cancelled'}), true);
  });
  testWidgets(
    'deslizar revela lixeira; convite vai ao servidor e resultado fica oculto por conta',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final service = RedeFake();
      var excluidos = 0;
      for (final estado in ['open', 'finished']) {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 300,
                  child: DueloDeslizavel(
                    key: ValueKey(estado),
                    duelo: {
                      'id': estado,
                      'status': estado,
                      'creator_id': 'eu',
                      if (estado == 'open') 'invited_user': 'outra',
                    },
                    conta: 'eu',
                    service: service,
                    onExcluido: () => excluidos++,
                    child: const SizedBox(
                      height: 90,
                      child: Center(child: Text('Duelo')),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final lixeira = find.byTooltip('Excluir duelo');
        expect(lixeira, findsNothing);
        await t.drag(find.text('Duelo'), const Offset(-140, 0));
        await t.pumpAndSettle();
        expect(lixeira, findsOneWidget);
        await t.tap(lixeira);
        await t.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        await t.tap(find.text('Excluir'));
        await t.pumpAndSettle();
      }
      expect(excluidos, 2);
      expect(service.chamadas, ['strider_hide_duel']);
      expect(await duelosOcultosNesteAparelho('eu'), {'finished'});
      expect(await duelosOcultosNesteAparelho('outra'), isEmpty);
    },
  );

  testWidgets(
    'Central filtra, recusa convite e marca notificações como lidas',
    (t) async {
      final service = NotificacoesFake();
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaNotificacoes(service: service),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Aceitar'), findsOneWidget);
      await t.tap(find.text('Recusar'));
      await t.pumpAndSettle();
      expect(service.rede.chamadas, ['strider_decline_duel']);
      expect(service.leituras, 1);
      expect(find.text('Aceitar'), findsNothing);
      await t.tap(find.text('Social'));
      await t.pumpAndSettle();
      expect(service.filtro, 'social');
      expect(find.text('Nenhuma notificação por enquanto.'), findsOneWidget);
      await t.tap(find.byTooltip('Marcar todas como lidas'));
      await t.pumpAndSettle();
      expect(service.leituras, 2);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Convite rápido oferece somente as três durações e pode ser cancelado',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => desafiarCorredor(
                  context,
                  id: 'a',
                  nome: 'Ana',
                  service: RedeFake(),
                ),
                child: const Text('Desafiar'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Desafiar'));
      await t.pumpAndSettle();
      expect(find.text('Diário'), findsOneWidget);
      expect(find.text('Fim de semana'), findsOneWidget);
      expect(find.text('Semanal'), findsOneWidget);
      expect(find.textContaining('convite privado'), findsOneWidget);
      await t.tap(find.text('Semanal'));
      await t.pumpAndSettle();
      expect(
        t
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Semanal'))
            .selected,
        true,
      );
      Navigator.of(t.element(find.text('ENVIAR CONVITE'))).pop();
      await t.pumpAndSettle();
      expect(find.text('Desafiar'), findsOneWidget);
    },
  );
  testWidgets(
    'Patentes mostram progresso real sem perder o histórico de prestígio',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: const HierarquiaPatentes(
            progressao: ProgressaoCorrida(
              kmCarreira: 1125,
              kmBase: 1000,
              prestigio: 1,
            ),
          ),
        ),
      );
      expect(find.text('Patente Atual'), findsOneWidget);
      expect(find.textContaining('125.0 / 200 km'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Lenda / Strider'), 250);
      await t.pumpAndSettle();
      expect(find.text('1.000 km ou mais'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
