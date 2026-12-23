import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strider/telas/detalhes_corrida.dart';
import 'package:strider/telas/tela_conquistas.dart';
import 'package:strider/ui/atalho_estante_trofeus.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/telas/historico_estatisticas.dart';
import 'package:strider/ui/card_corrida.dart';
import 'package:strider/ui/conquistas_periodo.dart';
import 'package:strider/ui/mapa_publicacao_feed.dart';
import 'package:strider/servico_armazenamento.dart';
import 'package:strider/servico_competicao.dart';
import 'package:strider/ui/resumo_estatisticas_corrida.dart';

class Medals extends ServicoCompeticao {
  @override
  Future<Map<String, dynamic>> ler(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async => {
    'items': [
      {
        'id': 'one',
        'title': 'Na semana',
        'unlocked': true,
        'unlocked_at': '2026-11-23T12:00:00',
        'description': '',
      },
      {
        'id': 'old',
        'title': 'Fora da semana',
        'unlocked': true,
        'unlocked_at': '2026-11-22T12:00:00',
        'description': '',
      },
      {
        'id': 'next',
        'title': 'Semana seguinte',
        'unlocked': true,
        'unlocked_at': '2026-11-30T00:00:00',
        'description': '',
      },
    ],
  };
}

void main() {
  test(
    'filtros delimitam dia, semana e virada de mês sem incluir registros futuros',
    () {
      Map<String, dynamic> r(String id, String date) => {
        'id': id,
        'data': date,
      };
      final list = [
        r('old', '2026-10-31T12:00:00'),
        r('month', '2026-11-01T12:00:00'),
        r('week', '2026-11-23T00:00:00'),
        r('today', '2026-11-26T12:00:00'),
        r('next', '2026-12-01T00:00:00'),
      ];
      final now = DateTime(2026, 11, 26, 15);
      expect(filtrarHistorico(list, 'Diário', now).map((r) => r['id']), [
        'today',
      ]);
      expect(filtrarHistorico(list, 'Semanal', now).map((r) => r['id']), [
        'week',
        'today',
      ]);
      expect(filtrarHistorico(list, 'Mensal', now).map((r) => r['id']), [
        'month',
        'week',
        'today',
      ]);
      expect(filtrarHistorico(list, 'Todo o histórico', now), hasLength(5));
    },
  );
  testWidgets('Minhas atividades filtra, abre detalhes e exclui por gesto', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 870);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    ServicoArmazenamento.identificarUsuario = () => null;
    Directory? pasta;
    addTearDown(() async {
      ServicoArmazenamento.identificarUsuario = () => null;
      await ServicoArmazenamento.fechar();
      if (pasta != null) await pasta!.delete(recursive: true);
    });
    await t.runAsync(() async {
      pasta = await Directory.systemTemp.createTemp('strider-atividades-');
      await databaseFactory.setDatabasesPath(pasta!.path);
      ServicoArmazenamento.identificarUsuario = () => 'outra-conta';
      await ServicoArmazenamento.salvarCorrida(
        id: 'other',
        distanciaKm: 5,
        segundosTotais: 1500,
        paceMedio: '5:00/km',
        rota: [],
        atividade: {'title': 'Corrida de outra conta', 'activity_type': 'run'},
      );
      ServicoArmazenamento.identificarUsuario = () => 'conta-atual';
      for (final (id, titulo, data) in [
        ('recent', 'Corrida no parque', DateTime.now()),
        ('old', 'Treino na pista', DateTime(2020, 1, 12, 12)),
      ]) {
        await ServicoArmazenamento.salvarCorrida(
          id: id,
          distanciaKm: 5,
          segundosTotais: 1500,
          paceMedio: '5:00/km',
          rota: id == 'old'
              ? [
                  {'lat': -22.9, 'lng': -43.2},
                  {'lat': -22.91, 'lng': -43.21},
                ]
              : [],
          concluidaEm: data,
          atividade: {
            'title': titulo,
            'activity_type': 'run',
            if (id == 'recent') 'moving_seconds': 1200,
          },
        );
      }
    });
    await t.runAsync(() async {
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: const HistoricoEstatisticas(minhasAtividades: true),
        ),
      );
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (find.text('Corrida no parque').evaluate().isEmpty &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await t.pump();
      }
    });
    await t.pumpAndSettle();
    expect(find.text('Minhas atividades'), findsOneWidget);
    expect(find.text('Treino na pista'), findsOneWidget);
    expect(find.text('Corrida de outra conta'), findsNothing);
    final cards = t.widgetList<CardCorrida>(find.byType(CardCorrida)).toList();
    expect(cards, hasLength(2));
    expect(cards.every((c) => c.resumoNoFeed && c.somenteLeitura), isTrue);
    expect(find.text('5.00 km'), findsNWidgets(2));
    expect(find.text('4:00 /km'), findsOneWidget);
    expect(find.text('5:00 /km'), findsOneWidget);
    expect(find.textContaining('Aguardando sincronização'), findsNWidgets(2));
    expect(find.byType(MapaPublicacaoFeed), findsOneWidget);
    expect(find.byType(ResumoEstatisticasCorrida), findsNothing);
    await t.runAsync(() async {
      Navigator.of(t.element(find.byType(HistoricoEstatisticas))).push(
        MaterialPageRoute<void>(builder: (_) => const HistoricoEstatisticas()),
      );
      await t.pump();
      final limite = DateTime.now().add(const Duration(seconds: 5));
      while (find.byType(ResumoEstatisticasCorrida).evaluate().isEmpty &&
          DateTime.now().isBefore(limite)) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await t.pump();
      }
    });
    await t.pumpAndSettle();
    expect(find.byType(ResumoEstatisticasCorrida), findsOneWidget);
    expect(find.text('Corrida no parque'), findsNothing);
    expect(find.text('10.00 km'), findsOneWidget);
    expect(find.text('5:00 /km'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Diário'));
    await t.pumpAndSettle();
    expect(find.text('Treino na pista'), findsNothing);
    await t.tap(find.text('Todo o histórico'));
    await t.enterText(find.byType(TextField), 'parque');
    await t.pumpAndSettle();
    expect(find.text('Treino na pista'), findsNothing);
    await t.tap(find.text('Corrida no parque'));
    await t.pumpAndSettle();
    expect(find.byType(DetalhesCorrida), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    Future<void> deslizar() async {
      await t.drag(find.text('Corrida no parque'), const Offset(-320, 0));
      await t.pumpAndSettle();
      expect(
        find.text('Tem certeza que deseja excluir esta atividade?'),
        findsOneWidget,
      );
    }

    await deslizar();
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(find.text('Corrida no parque'), findsOneWidget);
    await deslizar();
    await t.runAsync(() async {
      await t.tap(find.text('Excluir'));
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (find.text('Corrida no parque').evaluate().isNotEmpty &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await t.pump();
      }
    });
    await t.pumpAndSettle();
    expect(find.text('Nenhuma atividade encontrada.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Troféus e Estante removem moedas já conquistadas e mantêm Duelos',
    (t) async {
      const catalogo = [
        {
          'id': 'm1',
          'category': 'Moedas',
          'title': 'Trocados',
          'description': '50 moedas',
          'rarity': 'comum',
          'unlocked': true,
        },
        {
          'id': 'du1',
          'category': 'Duelos',
          'title': 'Primeiro Duelo',
          'description': 'Conclua um duelo',
          'rarity': 'comum',
          'unlocked': true,
        },
      ];
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: const TelaConquistas(
            localItems: catalogo,
            catalogoCompleto: true,
            somenteLeitura: true,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Moedas'), findsNothing);
      expect(find.text('Trocados'), findsNothing);
      expect(find.text('Primeiro Duelo'), findsOneWidget);
      expect(find.text('1 de 1 troféus conquistados'), findsOneWidget);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: const Scaffold(
            body: Center(
              child: AtalhoEstanteTrofeus(user: null, trofeusLocais: catalogo),
            ),
          ),
        ),
      );
      await t.tap(find.text('Estante de troféus'));
      await t.pumpAndSettle();
      expect(find.text('Trocados'), findsNothing);
      expect(find.text('Primeiro Duelo'), findsOneWidget);
      await t.tap(find.text('Todas as categorias'));
      await t.pumpAndSettle();
      expect(find.text('Moedas'), findsNothing);
      expect(find.text('Duelos'), findsOneWidget);
    },
  );

  testWidgets(
    'resumo recebe conquistas assíncronas e confirma só quando exibidas',
    (t) async {
      final fonte = Completer<List<Map<String, dynamic>>>();
      var exibidas = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ConquistasResultado(
              futuro: fonte.future,
              onExibidas: (_) => exibidas++,
            ),
          ),
        ),
      );
      expect(find.text('Verificando conquistas…'), findsOneWidget);
      fonte.complete([
        {'id': 'new', 'title': 'Nova conquista'},
      ]);
      await t.pumpAndSettle();
      expect(find.text('Nova conquista'), findsOneWidget);
      expect(exibidas, 1);
      await t.pump();
      expect(exibidas, 1);
    },
  );
  testWidgets('resumo fechado preserva conquistas ainda não apresentadas', (
    t,
  ) async {
    final fonte = Completer<List<Map<String, dynamic>>>();
    var exibidas = 0;
    await t.pumpWidget(
      MaterialApp(
        home: ConquistasResultado(
          futuro: fonte.future,
          onExibidas: (_) => exibidas++,
        ),
      ),
    );
    await t.pumpWidget(const MaterialApp(home: SizedBox()));
    fonte.complete([
      {'id': 'late', 'title': 'Confirmação tardia'},
    ]);
    await t.pumpAndSettle();
    expect(exibidas, 0);
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'troféus da semana usam data confirmada e deduplicam as consultas',
    (t) async {
      ServicoArmazenamento.identificarUsuario = () => 'period-test';
      addTearDown(() => ServicoArmazenamento.identificarUsuario = () => null);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ConquistasDoPeriodo(
                inicio: DateTime(2026, 11, 23),
                fim: DateTime(2026, 11, 30),
                service: Medals(),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Na semana'), findsOneWidget);
      expect(find.text('Fora da semana'), findsNothing);
      expect(find.text('Semana seguinte'), findsNothing);
      expect(find.text('23/11/2026'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
