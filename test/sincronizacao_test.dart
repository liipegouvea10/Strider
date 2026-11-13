import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strider/servico_armazenamento.dart';
import 'package:strider/repositorio_sincronizacao.dart';

Map<String, dynamic> copiar(Map<String, dynamic> v) =>
    Map<String, dynamic>.from(jsonDecode(jsonEncode(v)) as Map);
Map<String, dynamic> padrao() => {
  'moedas': 0,
  'crystals': 3000,
  'nivel': 1,
  'xp': 0,
  'kmTotal': 0.0,
  'corridas': 0,
  'nome': 'Corredor Strider',
  'avatar': '🏃',
  'molduraEquipada': 'Padrao',
  'moldurasCompradas': ['Padrao'],
};

class RemotoFalso implements RepositorioSincronizacao {
  @override
  String? usuarioAtual = 'ana';
  final perfil = padrao();
  final Map<String, Map<String, dynamic>> treinos = {};
  final recibos = <String>{};
  bool offline = false;
  bool perderResposta = false;
  int envios = 0;
  Future<void> Function()? antesEnviar;
  Future<void> Function()? duranteLeitura;
  @override
  Future<void> enviar(
    String usuario,
    String tipo,
    String id,
    Map<String, dynamic> dados,
  ) async {
    envios++;
    if (offline) throw const SocketException('offline');
    if (antesEnviar != null) await antesEnviar!();
    if (usuarioAtual != usuario) throw StateError('Conta mudou');
    if (tipo == 'run') {
      final runId = dados['id'] as String;
      if (!treinos.containsKey(runId)) {
        treinos[runId] = copiar(dados);
        perfil['moedas'] =
            (perfil['moedas'] as int) +
            (dados['distanciaKm'] as num).floor() * 50;
        perfil['corridas'] = (perfil['corridas'] as int) + 1;
        perfil['kmTotal'] =
            (perfil['kmTotal'] as double) + (dados['distanciaKm'] as num);
        var xp = (perfil['xp'] as int) + 180;
        var nivel = perfil['nivel'] as int;
        while (xp >= 500 && nivel < 99) {
          xp -= 500;
          nivel++;
        }
        perfil['xp'] = xp;
        perfil['nivel'] = nivel;
      }
    } else if (!recibos.contains(id)) {
      final frames = List<String>.from(perfil['moldurasCompradas'] as List);
      if (tipo == 'buy_frame' && !frames.contains(dados['frame'])) {
        final preco = ServicoArmazenamento.precosMolduras[dados['frame']]!;
        if ((perfil['crystals'] as int) < preco) {
          throw const OperacaoRejeitada('Insufficient coins');
        }
        perfil['crystals'] = (perfil['crystals'] as int) - preco;
        frames.add(dados['frame'] as String);
        perfil['moldurasCompradas'] = frames;
      }
      if (tipo == 'profile') {
        if (!frames.contains(dados['frame'])) {
          throw const OperacaoRejeitada('Invalid profile');
        }
        perfil['nome'] = dados['name'];
        perfil['avatar'] = dados['avatar'];
        perfil['molduraEquipada'] = dados['frame'];
      }
      recibos.add(id);
    }
    if (perderResposta) {
      perderResposta = false;
      throw TimeoutException('servidor confirmou, resposta perdida');
    }
  }

  @override
  Future<SnapshotRemoto> recuperar() async {
    if (offline) throw const SocketException('offline');
    final foto = SnapshotRemoto(
      copiar(perfil),
      treinos.values.map(copiar).toList(),
    );
    if (duranteLeitura != null) await duranteLeitura!();
    return foto;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Directory pasta;
  late RemotoFalso remoto;
  String? usuario;
  setUp(() async {
    pasta = await Directory.systemTemp.createTemp('strider_sync_');
    await databaseFactory.setDatabasesPath(pasta.path);
    SharedPreferences.setMockInitialValues({});
    usuario = 'ana';
    remoto = RemotoFalso();
    ServicoArmazenamento.identificarUsuario = () => usuario;
    ServicoArmazenamento.remoto = remoto;
    ServicoArmazenamento.aoSalvar = null;
  });
  tearDown(() async {
    ServicoArmazenamento.remoto = null;
    ServicoArmazenamento.aoSalvar = null;
    await ServicoArmazenamento.fechar();
    await pasta.delete(recursive: true);
  });
  Future<void> treino(String id) => ServicoArmazenamento.salvarCorrida(
    id: id,
    distanciaKm: 5,
    segundosTotais: 1500,
    paceMedio: '5:00/km',
    rota: [],
  );
  Future<void> editar({
    String nome = 'Ana',
    String frame = 'Padrao',
    List<String> frames = const ['Padrao'],
  }) async {
    final d = await ServicoArmazenamento.carregarDados();
    await ServicoArmazenamento.salvarDados(
      moedas: d['moedas'],
      nivel: d['nivel'],
      xp: d['xp'],
      kmTotal: d['kmTotal'],
      corridas: d['corridas'],
      nome: nome,
      avatar: '⚡',
      molduraEquipada: frame,
      moldurasCompradas: frames,
    );
  }

  test(
    'offline mantém treino e fila após reiniciar; conexão recupera sem perda',
    () async {
      remoto.offline = true;
      await treino('offline');
      await ServicoArmazenamento.sincronizar();
      expect(ServicoArmazenamento.estadoSync.value.pendentes, 1);
      await ServicoArmazenamento.fechar();
      expect((await ServicoArmazenamento.operacoesPendentes()).length, 1);
      remoto.offline = false;
      await ServicoArmazenamento.sincronizar();
      expect(await ServicoArmazenamento.operacoesPendentes(), isEmpty);
      expect((await ServicoArmazenamento.carregarDados())['moedas'], 250);
      expect(remoto.treinos.length, 1);
    },
  );
  test(
    'timeout depois do commit repete mesmo ID sem duplicar moedas nem XP',
    () async {
      await treino('retry');
      remoto.perderResposta = true;
      await ServicoArmazenamento.sincronizar();
      expect(remoto.perfil['moedas'], 250);
      expect((await ServicoArmazenamento.operacoesPendentes()).length, 1);
      await ServicoArmazenamento.sincronizar();
      expect(remoto.perfil['moedas'], 250);
      expect((await ServicoArmazenamento.carregarDados())['xp'], 180);
      expect(await ServicoArmazenamento.carregarCorridas(), hasLength(1));
    },
  );
  test(
    'instalação limpa restaura perfil, saldo, inventário e histórico do servidor',
    () async {
      await remoto.enviar('ana', 'run', 'remote', {
        'id': 'restaurado',
        'data': '2026-11-01T10:00:00Z',
        'distanciaKm': 5.0,
        'segundosTotais': 1500,
        'paceMedio': '5:00/km',
        'rota': [],
      });
      remoto.perfil['nome'] = 'Ana remota';
      remoto.perfil['avatar'] = '🔥';
      remoto.perfil['moldurasCompradas'] = ['Padrao', 'Neon'];
      remoto.perfil['molduraEquipada'] = 'Neon';
      await ServicoArmazenamento.sincronizar();
      final d = await ServicoArmazenamento.carregarDados();
      expect(d['nome'], 'Ana remota');
      expect(d['moedas'], 250);
      expect(d['molduraEquipada'], 'Neon');
      expect(
        (await ServicoArmazenamento.carregarCorridas()).single['id'],
        'restaurado',
      );
    },
  );
  test('chamadas simultâneas compartilham um único envio', () async {
    await treino('uma');
    await Future.wait(
      List.generate(12, (_) => ServicoArmazenamento.sincronizar()),
    );
    expect(remoto.envios, 1);
    expect(remoto.perfil['moedas'], 250);
  });
  test(
    'troca de conta durante envio mantém fila da conta original isolada',
    () async {
      await treino('ana');
      remoto.antesEnviar = () async {
        usuario = 'bia';
        remoto.usuarioAtual = 'bia';
      };
      await ServicoArmazenamento.sincronizar();
      expect(await ServicoArmazenamento.operacoesPendentes(), isEmpty);
      expect((await ServicoArmazenamento.carregarDados())['moedas'], 0);
      usuario = 'ana';
      remoto.usuarioAtual = 'ana';
      expect(await ServicoArmazenamento.operacoesPendentes(), hasLength(1));
      expect((await ServicoArmazenamento.carregarDados())['moedas'], 250);
    },
  );
  test('novo treino durante download do estado não é sobrescrito', () async {
    remoto.duranteLeitura = () => treino('durante-sync');
    await ServicoArmazenamento.sincronizar();
    expect((await ServicoArmazenamento.carregarDados())['moedas'], 250);
    expect(await ServicoArmazenamento.operacoesPendentes(), hasLength(1));
    remoto.duranteLeitura = null;
    await ServicoArmazenamento.sincronizar();
    expect((await ServicoArmazenamento.carregarDados())['corridas'], 1);
    expect(remoto.perfil['moedas'], 250);
  });
  test(
    'compra e perfil offline sincronizam em ordem e preservam preço do servidor',
    () async {
      await ServicoArmazenamento.sincronizar();
      for (var i = 0; i < 12; i++) {
        await treino('renda-$i');
      }
      await editar(
        nome: 'Ana Silva',
        frame: 'Neon',
        frames: ['Padrao', 'Neon'],
      );
      expect((await ServicoArmazenamento.carregarDados())['crystals'], 0);
      await ServicoArmazenamento.sincronizar();
      expect(remoto.perfil['crystals'], 0);
      expect(remoto.perfil['nome'], 'Ana Silva');
      expect(remoto.perfil['molduraEquipada'], 'Neon');
      expect(await ServicoArmazenamento.operacoesPendentes(), isEmpty);
    },
  );
  test(
    'compra rejeitada por gasto em outro aparelho preserva recibos para revisão',
    () async {
      for (var i = 0; i < 12; i++) {
        await treino('renda-$i');
      }
      await ServicoArmazenamento.sincronizar();
      await editar(frame: 'Neon', frames: ['Padrao', 'Neon']);
      remoto.perfil['crystals'] = 0;
      await ServicoArmazenamento.sincronizar();
      final fila = await ServicoArmazenamento.operacoesPendentes();
      expect(fila, hasLength(2));
      expect(fila.every((op) => op['erro'] != null), isTrue);
      expect(ServicoArmazenamento.estadoSync.value.rejeitados, 2);
      final d = await ServicoArmazenamento.carregarDados();
      expect(d['moedas'], 3000);
      expect(d['crystals'], 0);
      expect(d['moldurasCompradas'], ['Padrao']);
    },
  );
  test('visitante nunca envia dados sem vinculação explícita', () async {
    usuario = null;
    await treino('guest');
    await ServicoArmazenamento.sincronizar();
    expect(remoto.envios, 0);
    expect(await ServicoArmazenamento.operacoesPendentes(), isEmpty);
    usuario = 'ana';
    expect((await ServicoArmazenamento.carregarDados())['moedas'], 0);
  });
  test(
    'snapshot antigo da interface não sobrescreve recompensas ou saldo',
    () async {
      await treino('real');
      await ServicoArmazenamento.salvarDados(
        moedas: 99999,
        nivel: 99,
        xp: 999,
        kmTotal: 999,
        corridas: 999,
        nome: 'Nome válido',
        avatar: '🏃',
        molduraEquipada: 'Padrao',
        moldurasCompradas: ['Padrao'],
      );
      final d = await ServicoArmazenamento.carregarDados();
      expect(d['moedas'], 250);
      expect(d['corridas'], 1);
      expect(d['nivel'], 1);
    },
  );
  test(
    'upgrade SQLite v1 preserva dados e prepara fila e backup da conta',
    () async {
      final d = padrao()
        ..addAll({
          'moedas': 120,
          'xp': 180,
          'kmTotal': 5.0,
          'corridas': 1,
          'nome': 'Legado',
        });
      final corrida = {
        'id': 'legado',
        'data': '2026-11-01T10:00:00Z',
        'distanciaKm': 5.0,
        'segundosTotais': 1500,
        'paceMedio': '5:00/km',
        'rota': [],
      };
      final db = await databaseFactory.openDatabase(
        '${pasta.path}/strider.db',
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, v) async {
            await db.execute(
              'CREATE TABLE estados (conta TEXT PRIMARY KEY, dados TEXT NOT NULL)',
            );
            await db.execute(
              'CREATE TABLE corridas (conta TEXT NOT NULL,id TEXT NOT NULL,dados TEXT NOT NULL,PRIMARY KEY(conta,id))',
            );
            await db.insert('estados', {
              'conta': 'ana',
              'dados': jsonEncode(d),
            });
            await db.insert('corridas', {
              'conta': 'ana',
              'id': 'legado',
              'dados': jsonEncode(corrida),
            });
          },
        ),
      );
      await db.close();
      expect((await ServicoArmazenamento.carregarDados())['moedas'], 120);
      expect(await ServicoArmazenamento.operacoesPendentes(), hasLength(2));
      await ServicoArmazenamento.sincronizar();
      expect((await ServicoArmazenamento.carregarDados())['moedas'], 250);
      expect((await ServicoArmazenamento.carregarDados())['nome'], 'Legado');
      expect(await ServicoArmazenamento.carregarCorridas(), hasLength(1));
    },
  );
}
