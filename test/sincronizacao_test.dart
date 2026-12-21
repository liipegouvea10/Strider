import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strider/servico_armazenamento.dart';
import 'package:strider/modelos/parciais_corrida.dart';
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
  String? perderRespostaTipo;
  int envios = 0;
  final tiposEnviados = <String>[];
  final ocultas = <String>{};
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
    tiposEnviados.add(tipo);
    if (tipo == 'hide_activity') {
      ocultas.add(dados['id'] as String);
    } else if (tipo == 'run') {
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
    if (perderResposta || tipo == perderRespostaTipo) {
      perderResposta = false;
      perderRespostaTipo = null;
      throw TimeoutException('servidor confirmou, resposta perdida');
    }
  }

  @override
  Future<SnapshotRemoto> recuperar() async {
    if (offline) throw const SocketException('offline');
    final foto = SnapshotRemoto(
      copiar(perfil),
      treinos.values
          .map(
            (treino) =>
                copiar(treino)..['_oculta'] = ocultas.contains(treino['id']),
          )
          .toList(),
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
    'ocultar offline sincroniza antes do envio e sobrevive à restauração',
    () async {
      await treino('oculta');
      remoto.offline = true;
      await ServicoArmazenamento.ocultarAtividade('oculta');
      await ServicoArmazenamento.ocultarAtividade('oculta');
      expect(await ServicoArmazenamento.carregarCorridas(), isEmpty);
      await ServicoArmazenamento.sincronizar();
      expect(await ServicoArmazenamento.operacoesPendentes(), hasLength(2));

      remoto.offline = false;
      remoto.perderRespostaTipo = 'hide_activity';
      await ServicoArmazenamento.sincronizar();
      expect(remoto.tiposEnviados, ['hide_activity']);
      await ServicoArmazenamento.sincronizar();
      expect(remoto.tiposEnviados, ['hide_activity', 'hide_activity', 'run']);
      expect(await ServicoArmazenamento.operacoesPendentes(), isEmpty);
      expect(await ServicoArmazenamento.carregarCorridas(), isEmpty);
      expect(
        (await ServicoArmazenamento.carregarCorridas(
          incluirOcultas: true,
        )).single['_oculta'],
        isTrue,
      );
    },
  );

  test('caminhada e ciclismo são salvos sem pontuar como corrida', () async {
    final antes = await ServicoArmazenamento.carregarDados();
    for (final tipo in ['walk', 'cycle']) {
      await ServicoArmazenamento.salvarCorrida(
        id: tipo,
        distanciaKm: 5,
        segundosTotais: 1500,
        paceMedio: '—',
        rota: [],
        usarBoost: true,
        atividade: {'activity_type': tipo},
      );
    }
    final locais = await ServicoArmazenamento.carregarCorridas();
    final depois = await ServicoArmazenamento.carregarDados();
    expect(
      locais.map((item) => item['atividade']['activity_type']),
      unorderedEquals(['walk', 'cycle']),
    );
    expect(locais.every((item) => item['boostSolicitado'] == null), isTrue);
    for (final campo in ['kmTotal', 'corridas', 'xp', 'moedas']) {
      expect(depois[campo], antes[campo]);
    }
    await ServicoArmazenamento.sincronizar();
    expect(remoto.treinos, isEmpty);
    expect(remoto.envios, 2);
  });

  test(
    'checkpoint sobrevive ao reinício e sai na transação que finaliza o treino',
    () async {
      final parciais = ParciaisCorrida()..registrar(1050, 330000, null);
      final checkpoint = {
        'id': 'recuperada',
        'ms': 330000,
        'rota': [
          {'lat': -22.9, 'lng': -43.1},
        ],
        'parciais': parciais.checkpoint(),
      };
      await ServicoArmazenamento.gravarTreinoEmAndamento('ana', checkpoint);
      await ServicoArmazenamento.fechar();
      usuario = 'bruno';
      expect(
        await ServicoArmazenamento.carregarTreinoEmAndamento('bruno'),
        isNull,
      );
      usuario = 'ana';
      final salvo = (await ServicoArmazenamento.carregarTreinoEmAndamento(
        'ana',
      ))!;
      expect(salvo, checkpoint);
      final recuperadas = ParciaisCorrida.restaurar(
        Map<String, dynamic>.from(salvo['parciais'] as Map),
      );
      parciais.registrar(450, 470000, null);
      recuperadas.registrar(450, 470000, null);
      expect(recuperadas.resumo(480000), parciais.resumo(480000));
      await treino('recuperada');
      expect(
        await ServicoArmazenamento.carregarTreinoEmAndamento('ana'),
        isNull,
      );
      expect(
        (await ServicoArmazenamento.carregarCorridas()).single['_sync'],
        'pendente',
      );
      expect((await ServicoArmazenamento.carregarDados())['kmTotal'], 5);
      await ServicoArmazenamento.sincronizar();
      expect(
        (await ServicoArmazenamento.carregarCorridas()).single['_sync'],
        isNull,
      );
    },
  );

  test(
    'Feed offline preserva mídia e repete o post com o mesmo ID após timeout',
    () async {
      remoto.offline = true;
      final anexo = await File('${pasta.path}/foto.png').writeAsString('foto');
      expect(
        await ServicoArmazenamento.enfileirarPublicacao('ana', {
          'id': 'post-id',
          'run': 'treino-post',
          'caption': 'Meu treino',
          'arquivo': anexo.path,
        }),
        isFalse,
      );
      // Mesmo se o post tiver entrado primeiro, o treino remoto precede o Feed.
      await treino('treino-post');
      await ServicoArmazenamento.fechar();
      expect(await anexo.exists(), isTrue);
      expect((await ServicoArmazenamento.operacoesPendentes()).length, 2);
      remoto.offline = false;
      remoto.perderRespostaTipo = ServicoArmazenamento.filaFeed;
      await ServicoArmazenamento.sincronizar();
      expect(remoto.treinos.keys, ['treino-post']);
      expect(remoto.recibos, {'post-id'});
      expect(
        (await ServicoArmazenamento.operacoesPendentes()).single['id'],
        'post-id',
      );
      expect(await anexo.exists(), isTrue);
      await ServicoArmazenamento.sincronizar();
      expect(remoto.recibos, {'post-id'});
      expect(await ServicoArmazenamento.operacoesPendentes(), isEmpty);
      expect(await anexo.exists(), isFalse);
    },
  );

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
      // A moldura removida do catálogo passa a Sem moldura.
      expect(d['molduraEquipada'], 'Padrao');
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
  test('perfil offline sincroniza sem compras locais', () async {
    await ServicoArmazenamento.sincronizar();
    await editar(nome: 'Ana Silva', frame: 'Padrao', frames: ['Padrao']);
    await ServicoArmazenamento.sincronizar();
    expect(remoto.perfil['nome'], 'Ana Silva');
    await expectLater(
      editar(nome: 'Ana', frame: 'paid_fogo', frames: ['Padrao', 'paid_fogo']),
      throwsStateError,
    );
  });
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
