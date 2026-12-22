import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strider/telas/historico_duelos.dart';
import 'package:strider/telas/detalhes_semana.dart';
import 'package:strider/ui/avatar_ampliado.dart';
import 'package:strider/ui/barra_comparativa_duelo.dart';
import 'package:strider/ui/cores_strider.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/ui/botao_seguir.dart';
import 'feed_amigos_test.dart' show FakeFeed;

Map<String, dynamic> dueloTeste() => {
  'id': 'duel-1',
  'creator_id': 'me',
  'opponent_id': 'other',
  'creator_name': 'Felipe',
  'opponent_name': 'Ana',
  'status': 'finished',
  'winner_side': 0,
  'score_a': 3.0,
  'score_b': 2.0,
  'period': 'day',
  'starts_at': '2026-11-25T00:00:00Z',
  'ends_at': '2026-11-26T00:00:00Z',
  'profile_side': 0,
  'creator_card': {'avatar': '🏃', 'rank': 'Aspirante'},
  'opponent_card': {'avatar': '🏃', 'rank': 'Corredor'},
};

class HistoricoFake extends FakeFeed {
  HistoricoFake({
    this.viewerSide = 0,
    this.ativo = false,
    this.comCorrida = false,
  });
  final int viewerSide;
  final bool ativo, comCorrida;
  final calls = <Map<String, dynamic>>[];
  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    calls.add({'fn': fn, ...params});
    if (fn == 'strider_duel_history') {
      return {
        'total': params['p_period'] == 'month' ? 0 : 1,
        'items': params['p_period'] == 'month' ? [] : [dueloTeste()],
      };
    }
    if (fn == 'strider_duel_progress') {
      return {
        'duel': ativo
            ? {
                ...dueloTeste(),
                'status': 'active',
                'ends_at': '2099-01-01T00:00:00Z',
              }
            : dueloTeste(),
        'metrics': [
          {'side': 0, 'km': 3, 'seconds': 900, 'kcal': 200, 'runs': 1},
          {'side': 1, 'km': 2, 'seconds': 660, 'kcal': null, 'runs': 1},
        ],
        'runs': [
          if (comCorrida)
            {
              'name': 'Felipe',
              'title': 'Minha conquista de hoje',
              'recorded_at': '2026-11-25T12:00:00',
              'km': 1.54,
              'seconds': 1231,
              'post_id': 'post-1',
            },
        ],
        'viewer_side': viewerSide,
      };
    }
    return super.pagina(fn, params);
  }
}

void main() {
  testWidgets('vaga aberta alinha as fotos e omite o placar', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 760);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.65)),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 34),
              child: ArenaDueloCard(
                duelo: {
                  ...dueloTeste(),
                  'status': 'open',
                  'creator_name': 'Corredor Strider com nome comprido',
                  'opponent_name': null,
                  'opponent_id': null,
                  'opponent_card': null,
                },
              ),
            ),
          ),
        ),
      ),
    );
    final foto = find.byType(StriderAvatar);
    final vaga = find.byIcon(Icons.person_add_alt_1_outlined);
    expect(t.getCenter(foto).dy, closeTo(t.getCenter(vaga).dy, .1));
    expect(t.getCenter(foto).dy, closeTo(t.getCenter(find.text('VS')).dy, .1));
    expect(find.text('Vaga aberta'), findsOneWidget);
    expect(find.textContaining(' KM'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'corrida contabilizada mantém título, data e ritmo em linhas próprias',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 800);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: AcompanharDuelo(
              id: 'duel-1',
              service: HistoricoFake(ativo: true, comCorrida: true),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final titulo = find.text('Minha conquista de hoje');
      await t.scrollUntilVisible(titulo, 200);
      final linha = find
          .ancestor(of: titulo, matching: find.byType(InkWell))
          .first;
      expect(t.widget<InkWell>(linha).onTap, isNotNull);
      final data = find.text('Felipe · 25/11/2026');
      final ritmo = find.text('13:19/km');
      expect(t.getCenter(titulo).dy, lessThan(t.getCenter(data).dy));
      expect(t.getCenter(data).dy, lessThan(t.getCenter(ritmo).dy));
      expect(t.getSize(ritmo).height, lessThan(35));
      expect(t.takeException(), isNull);
    },
  );

  for (final lado in [0, 1]) {
    testWidgets('duelo ativo coloca a conta do lado esquerdo: lado $lado', (
      t,
    ) async {
      final service = HistoricoFake(viewerSide: lado, ativo: true);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: AcompanharDuelo(id: 'duel-1', service: service),
        ),
      );
      await t.pumpAndSettle();
      final barra = find.byType(BarraComparativaDuelo);
      expect(barra, findsOneWidget);
      expect(find.text('Seu lado'), findsNothing);
      expect(find.text('Você'), findsNWidgets(2));
      expect(
        t
            .widgetList<Text>(find.text('Você'))
            .map((texto) => texto.style?.color),
        everyElement(StriderUI.activeText),
      );
      expect(
        t
            .widgetList<PremiumCard>(find.byType(PremiumCard))
            .map((card) => card.borderColor),
        everyElement(Colors.transparent),
      );
      expect(
        t.getCenter(find.text('Felipe')).dx < t.getCenter(find.text('Ana')).dx,
        lado == 0,
      );
      final esquerdo = find.byKey(const ValueKey('barra-duelo-esquerda'));
      expect(
        t.getSize(esquerdo).width,
        closeTo(t.getSize(barra).width * (lado == 0 ? .6 : .4), .01),
      );
      final fundo =
          t.widget<DecoratedBox>(esquerdo).decoration as BoxDecoration;
      expect(fundo.gradient == gradienteVerde, lado == 0);
      expect(
        find.text(
          lado == 0 ? 'Você lidera por 1,00 km' : 'Você está 1,00 km atrás',
        ),
        findsOneWidget,
      );
      final metricaEsquerda = find.text(lado == 0 ? '3.00 km' : '2.00 km');
      final metricaDireita = find.text(lado == 0 ? '2.00 km' : '3.00 km');
      expect(
        t.getCenter(metricaEsquerda).dx,
        lessThan(t.getCenter(metricaDireita).dx),
      );
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('barra muda de liderança e volta ao meio no empate', (t) async {
    Future<void> placar(num a, num b) async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BarraComparativaDuelo(
              distanciaEsquerda: a,
              distanciaDireita: b,
              nomeEsquerda: 'Felipe',
              nomeDireita: 'Ana',
              participante: true,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    final barra = find.byType(BarraComparativaDuelo);
    final esquerdo = find.byKey(const ValueKey('barra-duelo-esquerda'));
    await placar(0, 0);
    expect(find.text('Aguardando a primeira corrida'), findsOneWidget);
    expect(t.getSize(esquerdo).width, t.getSize(barra).width / 2);
    await placar(8, 5);
    expect(t.getSize(esquerdo).width, greaterThan(t.getSize(barra).width / 2));
    await placar(8, 8);
    expect(find.text('Duelo empatado'), findsOneWidget);
    expect(t.getSize(esquerdo).width, t.getSize(barra).width / 2);
    await placar(8, 10);
    expect(t.getSize(esquerdo).width, lessThan(t.getSize(barra).width / 2));
  });
  test(
    'resultado usa a perspectiva do corredor e não inventa dados ausentes',
    () {
      final d = dueloTeste();
      expect(resultadoDuelo(d, side: 0), 'VITÓRIA');
      expect(resultadoDuelo(d, side: 1), 'DERROTA');
      expect(resultadoDuelo({...d, 'status': 'draw'}, side: 1), 'EMPATE');
      expect(
        metricText('Ritmo Médio', 0, d, [
          {'side': 0, 'km': 3, 'seconds': 900},
        ]),
        '5:00/km',
      );
      expect(
        metricText('Ritmo Médio', 0, d, [
          {'side': 0, 'km': 1, 'seconds': 300},
        ]),
        '—',
      );
      expect(
        metricText('Calorias', 1, d, [
          {'side': 1, 'km': 2, 'seconds': 660},
        ]),
        '—',
      );
    },
  );
  test('semana e mês filtram datas reais sem descartar o começo do mês', () {
    final now = DateTime(2026, 11, 26);
    final rows = [
      {'data': DateTime(2026, 11, 1).toIso8601String()},
      {'data': DateTime(2026, 11, 25).toIso8601String()},
      {'data': DateTime(2026, 12, 1).toIso8601String()},
    ];
    expect(
      filtrarCorridasPeriodo(
        rows,
        inicioPeriodoCorridas(now, false),
        DateTime(2026, 11, 30),
      ).length,
      1,
    );
    expect(
      filtrarCorridasPeriodo(
        rows,
        inicioPeriodoCorridas(now, true),
        DateTime(2026, 12),
      ).length,
      2,
    );
  });
  testWidgets('histórico filtra Mensal e abre resultado sem editar o duelo', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = HistoricoFake();
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: HistoricoDuelos(user: 'me', service: service),
      ),
    );
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.text('VITÓRIA')).style?.color, verdeStrider);
    await t.tap(find.text('VITÓRIA'));
    await t.pumpAndSettle();
    expect(find.text('Resultado do Duelo'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Compartilhar Resultado'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await t.pumpAndSettle();
    expect(find.text('Compartilhar Resultado'), findsOneWidget);
    expect(find.text('200 kcal'), findsOneWidget);
    expect(find.text('ACEITAR DESAFIO'), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Mensal'));
    await t.tap(find.text('Mensal'));
    await t.pumpAndSettle();
    expect(service.calls.last['p_period'], 'month');
    expect(find.text('Nenhum duelo concluído neste filtro.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('avatar ampliado mantém moldura e oferece zoom e fechar', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  ampliarAvatar(context, avatar: '🏃', frame: 'km_5'),
              child: const Text('Foto'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Foto'));
    await t.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(t.widget<StriderAvatar>(find.byType(StriderAvatar)).frameId, 'km_5');
    await t.tap(find.byTooltip('Fechar foto'));
    await t.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });
  testWidgets('Seguir neutro e Seguindo iluminado preservam ação', (t) async {
    var n = 0;
    for (final following in [false, true]) {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BotaoSeguir(following: following, onTap: () => n++),
          ),
        ),
      );
      expect(t.widget<BotaoRelevo>(find.byType(BotaoRelevo)).ativo, following);
      await t.tap(find.byType(BotaoSeguir));
    }
    expect(n, 2);
  });
  testWidgets('Semana e Mês recalculam indicadores em uma tela de celular', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final rows = [
      {
        'data': DateTime(now.year, now.month, now.day).toIso8601String(),
        'distanciaKm': 2.0,
        'segundosTotais': 600,
        'atividade': {
          'kcal': 100,
          'splits': [
            {'e': 3},
          ],
        },
      },
      {
        'data': DateTime(now.year, now.month, 1).toIso8601String(),
        'distanciaKm': 3.0,
        'segundosTotais': 900,
        'atividade': {
          'kcal': 150,
          'splits': [
            {'e': 5},
          ],
        },
      },
    ];
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: DetalhesSemana(corridas: rows),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Semana'), findsOneWidget);
    await t.tap(find.text('Mês'));
    await t.pumpAndSettle();
    expect(find.text('5.00 km'), findsOneWidget);
    expect(find.text('250 kcal'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
