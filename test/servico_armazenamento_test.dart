import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strider/servico_armazenamento.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Directory pasta;

  setUp(() async {
    pasta = await Directory.systemTemp.createTemp('strider_test_');
    await databaseFactory.setDatabasesPath(pasta.path);
    SharedPreferences.setMockInitialValues({});
    ServicoArmazenamento.identificarUsuario = () => null;
  });
  tearDown(() async {
    await ServicoArmazenamento.fechar();
    await pasta.delete(recursive: true);
  });

  Future<void> treino(String id, {double km = 5}) =>
      ServicoArmazenamento.salvarCorrida(
        id: id,
        distanciaKm: km,
        segundosTotais: 1500,
        paceMedio: '5:00/km',
        rota: [
          {'lat': -23.0, 'lng': -46.0},
        ],
      );

  test(
    'ciclismo conserva detalhes privados sem gerar Honra, XP ou km de carreira',
    () async {
      final before = await ServicoArmazenamento.carregarDados();
      await ServicoArmazenamento.salvarCorrida(
        id: 'bike',
        distanciaKm: 10,
        segundosTotais: 1200,
        paceMedio: '2:00/km',
        rota: [],
        atividade: {
          'activity_type': 'cycle',
          'title': 'Pedalada',
          'private_notes': 'Pessoal',
          'media': [],
        },
      );
      final after = await ServicoArmazenamento.carregarDados();
      for (final key in ['moedas', 'xp', 'kmTotal', 'corridas']) {
        expect(after[key], before[key], reason: key);
      }
      final history = await ServicoArmazenamento.carregarCorridas();
      expect(history.single['atividade']['private_notes'], 'Pessoal');
    },
  );
  test(
    'falha na atualização das recompensas reverte também o histórico',
    () async {
      await ServicoArmazenamento.carregarDados();
      final db = await databaseFactory.openDatabase('${pasta.path}/strider.db');
      await db.execute(
        '''CREATE TRIGGER falhar_progresso BEFORE INSERT ON estados
      WHEN json_extract(NEW.dados, '\$.corridas') > 0
      BEGIN SELECT RAISE(ABORT, 'falha simulada'); END''',
      );
      await expectLater(treino('retry'), throwsA(isA<DatabaseException>()));
      expect(await ServicoArmazenamento.carregarCorridas(), isEmpty);
      expect((await ServicoArmazenamento.carregarDados())['moedas'], 0);
      await db.execute('DROP TRIGGER falhar_progresso');
      await treino('retry');
      expect((await ServicoArmazenamento.carregarDados())['moedas'], 250);
      expect(await ServicoArmazenamento.carregarCorridas(), hasLength(1));
    },
  );

  test(
    'exclusão confirmada apaga somente a conta e sua fila, preservando visitante',
    () async {
      await treino('visitante');
      ServicoArmazenamento.identificarUsuario = () => 'conta-excluir';
      await treino('pessoal');
      final db = await databaseFactory.openDatabase('${pasta.path}/strider.db');
      await db.insert('sync_backups', {
        'conta': 'conta-excluir',
        'dados': '{}',
      });
      await ServicoArmazenamento.excluirConta(
        conta: 'conta-excluir',
        excluirRemoto: () async {},
      );
      for (final table in [
        'estados',
        'corridas',
        'sync_fila',
        'sync_backups',
      ]) {
        expect(
          await db.query(
            table,
            where: 'conta = ?',
            whereArgs: ['conta-excluir'],
          ),
          isEmpty,
        );
      }
      ServicoArmazenamento.identificarUsuario = () => null;
      expect(await ServicoArmazenamento.carregarCorridas(), hasLength(1));
    },
  );

  test(
    'falha remota na exclusão preserva corridas e operações locais',
    () async {
      ServicoArmazenamento.identificarUsuario = () => 'conta-excluir';
      await treino('preservar');
      final pending = await ServicoArmazenamento.operacoesPendentes();
      await expectLater(
        ServicoArmazenamento.excluirConta(
          conta: 'conta-excluir',
          excluirRemoto: () async => throw StateError('offline'),
        ),
        throwsStateError,
      );
      expect(await ServicoArmazenamento.carregarCorridas(), hasLength(1));
      expect(await ServicoArmazenamento.operacoesPendentes(), pending);
    },
  );

  test(
    'migra preferências e histórico sem apagar nem premiar dados antigos',
    () async {
      SharedPreferences.setMockInitialValues({
        'moedas': 390,
        'xp': 300,
        'nivel': 4,
        'kmTotal': 42.0,
        'corridas': 8,
        'nome': 'Ana',
        'moldurasCompradas': ['Padrao', 'Neon'],
        'strider_historico_corridas': [
          jsonEncode({'id': 'antiga', 'distanciaKm': 3.0}),
        ],
      });
      final dados = await ServicoArmazenamento.carregarDados();
      expect(dados['moedas'], 390);
      expect(dados['nome'], 'Ana');
      expect(dados['moldurasCompradas'], ['Padrao', 'Neon']);
      expect(await ServicoArmazenamento.carregarCorridas(), hasLength(1));
      await ServicoArmazenamento.fechar();
      expect((await ServicoArmazenamento.carregarDados())['kmTotal'], 42.0);
      expect((await SharedPreferences.getInstance()).getInt('moedas'), 390);
      expect(await ServicoArmazenamento.carregarCorridas(), hasLength(1));
    },
  );

  test(
    'tentativas simultâneas do mesmo treino concedem recompensa uma única vez',
    () async {
      await Future.wait(List.generate(8, (_) => treino('mesmo-id')));
      final dados = await ServicoArmazenamento.carregarDados();
      expect(dados['moedas'], 250);
      expect(dados['xp'], 180);
      expect(dados['kmTotal'], 5.0);
      expect(dados['corridas'], 1);
      expect(await ServicoArmazenamento.carregarCorridas(), hasLength(1));
    },
  );

  test(
    'treinos concorrentes preservam totais e evolução de nível após reabrir',
    () async {
      await Future.wait(List.generate(6, (i) => treino('treino-$i')));
      await ServicoArmazenamento.fechar();
      final dados = await ServicoArmazenamento.carregarDados();
      expect(dados['moedas'], 1500);
      expect(dados['kmTotal'], 30.0);
      expect(dados['corridas'], 6);
      expect(dados['nivel'], 3);
      expect(dados['xp'], 80);
    },
  );

  test(
    'contas e visitante ficam isolados; legado não é atribuído a outra pessoa',
    () async {
      SharedPreferences.setMockInitialValues({'moedas': 999});
      ServicoArmazenamento.identificarUsuario = () => 'ana';
      await treino('ana-1');
      ServicoArmazenamento.identificarUsuario = () => 'bia';
      expect((await ServicoArmazenamento.carregarDados())['moedas'], 0);
      expect(await ServicoArmazenamento.carregarCorridas(), isEmpty);
      ServicoArmazenamento.identificarUsuario = () => null;
      expect((await ServicoArmazenamento.carregarDados())['moedas'], 999);
      ServicoArmazenamento.identificarUsuario = () => 'ana';
      expect((await ServicoArmazenamento.carregarDados())['moedas'], 250);
    },
  );

  test(
    'mesmo ID com dados diferentes é recusado sem perder o treino original',
    () async {
      await treino('colisao');
      await expectLater(treino('colisao', km: 8), throwsArgumentError);
      expect((await ServicoArmazenamento.carregarDados())['kmTotal'], 5.0);
      expect(
        (await ServicoArmazenamento.carregarCorridas()).single['distanciaKm'],
        5.0,
      );
    },
  );

  test(
    'distância inválida não deixa histórico ou recompensas parciais',
    () async {
      for (final km in [0.0, -1.0, double.nan, double.infinity]) {
        await expectLater(treino('invalido', km: km), throwsArgumentError);
      }
      expect((await ServicoArmazenamento.carregarDados())['moedas'], 0);
      expect(await ServicoArmazenamento.carregarCorridas(), isEmpty);
    },
  );

  test(
    'migração corrompida falha sem sobrescrever a origem e permite recuperação',
    () async {
      SharedPreferences.setMockInitialValues({
        'moedas': 345,
        'strider_historico_corridas': ['json inválido'],
      });
      await expectLater(
        ServicoArmazenamento.carregarDados(),
        throwsFormatException,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('moedas'), 345);
      await prefs.setStringList('strider_historico_corridas', []);
      expect((await ServicoArmazenamento.carregarDados())['moedas'], 345);
    },
  );
}
