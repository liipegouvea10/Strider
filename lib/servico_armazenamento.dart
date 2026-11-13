import 'anticheat_corrida.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'repositorio_sincronizacao.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// Treino e recompensas são gravados na mesma transação SQLite.
/// Preferências antigas permanecem intactas, migradas apenas para o visitante.
class ServicoArmazenamento {
  static RepositorioSincronizacao? remoto;
  static void Function()? aoSalvar;
  static const precosMolduras = {
    'Branco': 500,
    'Verde': 600,
    'Azul': 750,
    'Rosa': 900,
    'Laranja': 1000,
    'Violeta': 1200,
    'Prata': 1500,
    'Aqua': 2500,
    'Neon': 3000,
    'Cyber': 4500,
    'Cromo': 3500,
    'Aurora': 4000,
    'Eletrico': 5000,
    'Oceano': 2750,
    'Magenta': 3250,
    'Ouro': 10000,
    'Fogo': 12000,
    'Rubi': 11000,
    'Titanio': 12500,
    'Solar': 13500,
    'Obsidiana': 14000,
    'Diamante': 15000,
  };
  static final catalogoPrecos = Map<String, int>.of(precosMolduras);
  static final estadoSync = ValueNotifier<EstadoSincronizacao>(
    const EstadoSincronizacao(),
  );
  static final Map<String, Future<void>> _sincronizacoes = {};
  static final Set<String> _excluindo = {};
  static String get contaAtual => _conta;
  static String? Function() identificarUsuario = () => null;
  static Future<Database>? _abertura;
  static String get _conta => identificarUsuario() ?? 'visitante';
  static Future<Database> _banco() => _abertura ??= _abrir();

  static Future<Database> _abrir() async {
    try {
      return await openDatabase(
        '${await getDatabasesPath()}/strider.db',
        version: 2,
        onCreate: (db, version) async {
          await db.execute(
            'CREATE TABLE estados (conta TEXT PRIMARY KEY, dados TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE corridas (conta TEXT NOT NULL, id TEXT NOT NULL, dados TEXT NOT NULL, PRIMARY KEY (conta, id))',
          );
          await _criarFila(db);
        },
        onUpgrade: (db, anterior, atual) async {
          if (anterior < 2) {
            await _criarFila(db);
            final estados = await db.query(
              'estados',
              where: 'conta <> ?',
              whereArgs: ['visitante'],
            );
            for (final estado in estados) {
              final conta = estado['conta'] as String;
              await db.insert('sync_backups', {
                'conta': conta,
                'dados': estado['dados'],
              });
              final corridas = await db.query(
                'corridas',
                where: 'conta = ?',
                whereArgs: [conta],
                orderBy: 'rowid',
              );
              for (final corrida in corridas) {
                await _enfileirar(
                  db,
                  conta,
                  'run',
                  Map<String, dynamic>.from(
                    jsonDecode(corrida['dados'] as String) as Map,
                  ),
                );
              }
              final perfil = Map<String, dynamic>.from(
                jsonDecode(estado['dados'] as String) as Map,
              );
              for (final frame in List<String>.from(
                perfil['moldurasCompradas'] as List,
              )) {
                if (frame != 'Padrao') {
                  await _enfileirar(db, conta, 'buy_frame', {'frame': frame});
                }
              }
              await _enfileirar(db, conta, 'profile', {
                'name': perfil['nome'],
                'avatar': perfil['avatar'],
                'frame': perfil['molduraEquipada'],
              });
            }
          }
        },
      );
    } catch (_) {
      _abertura = null;
      rethrow;
    }
  }

  static Map<String, dynamic> _padrao() => {
    'moedas': 0,
    'crystals': 0,
    'nivel': 1,
    'xp': 0,
    'kmTotal': 0.0,
    'fisico': null,
    'prestigio': 0,
    'prestigioBaseKm': 0.0,
    'corridas': 0,
    'nome': 'Corredor Strider',
    'avatar': '🏃',
    'molduraEquipada': 'Padrao',
    'moldurasCompradas': ['Padrao'],
  };

  static Future<Map<String, dynamic>> _ler(Transaction tx, String conta) async {
    if (_excluindo.contains(conta)) {
      throw StateError('Exclusão de conta em andamento.');
    }
    final rows = await tx.query(
      'estados',
      where: 'conta = ?',
      whereArgs: [conta],
    );
    if (rows.isNotEmpty) {
      final cached = Map<String, dynamic>.from(
        jsonDecode(rows.single['dados'] as String) as Map,
      );
      if (!cached.containsKey('crystals')) {
        cached['crystals'] = cached['moedas'] ?? 0;
        cached['moedas'] = 0;
      }
      return cached;
    }
    final dados = _padrao();
    if (conta == 'visitante') {
      final prefs = await SharedPreferences.getInstance();
      for (final chave in dados.keys.toList()) {
        final valor = prefs.get(chave);
        if (valor != null) dados[chave] = valor;
      }
      // Dados inválidos interrompem a transação; a origem nunca é apagada.
      for (final item
          in (prefs.getStringList('strider_historico_corridas') ?? <String>[])
              .reversed) {
        final corrida = Map<String, dynamic>.from(jsonDecode(item) as Map);
        await tx.insert('corridas', {
          'conta': conta,
          'id': corrida['id'] as String,
          'dados': jsonEncode(corrida),
        });
      }
    }
    await _gravar(tx, conta, dados);
    return dados;
  }

  static Future<void> _gravar(
    Transaction tx,
    String conta,
    Map<String, dynamic> dados,
  ) async {
    await tx.insert('estados', {
      'conta': conta,
      'dados': jsonEncode(dados),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<Map<String, dynamic>> carregarDados() async {
    final conta = _conta;
    final db = await _banco();
    return db.transaction((tx) => _ler(tx, conta));
  }

  static Future<void> cachePerfilFisico(
    String conta,
    Map<String, dynamic>? perfil,
  ) async {
    if (contaAtual != conta || conta == 'visitante') {
      throw StateError('A conta mudou.');
    }
    final db = await _banco();
    await db.transaction((tx) async {
      if (contaAtual != conta) throw StateError('A conta mudou.');
      final dados = await _ler(tx, conta);
      dados['fisico'] = perfil;
      await _gravar(tx, conta, dados);
    });
  }

  static Future<void> salvarDados({
    required int moedas,
    required int nivel,
    required int xp,
    required double kmTotal,
    required int corridas,
    required String nome,
    required String avatar,
    required String molduraEquipada,
    required List<String> moldurasCompradas,
  }) async {
    if (moedas < 0 ||
        nivel < 1 ||
        xp < 0 ||
        !kmTotal.isFinite ||
        kmTotal < 0 ||
        corridas < 0) {
      throw ArgumentError('Progresso inválido.');
    }
    final conta = _conta;
    final db = await _banco();
    await db.transaction((tx) async {
      final atuais = await _ler(tx, conta);
      if (nome.trim().isEmpty ||
          nome.trim().runes.length > 80 ||
          avatar.isEmpty ||
          avatar.runes.length > 100) {
        throw ArgumentError('Nome ou avatar inválido.');
      }
      final inventario = List<String>.from(atuais['moldurasCompradas'] as List);
      var saldo = (atuais['crystals'] as num? ?? 0).toInt();
      for (final frame in moldurasCompradas.toSet()) {
        if (inventario.contains(frame)) continue;
        final preco = catalogoPrecos[frame];
        if (preco == null || saldo < preco) {
          throw StateError('Saldo insuficiente ou moldura inválida.');
        }
        saldo -= preco;
        inventario.add(frame);
        if (conta != 'visitante') {
          await _enfileirar(tx, conta, 'buy_frame', {
            'frame': frame,
            'expected_price': preco,
            'currency': 'crystals',
          });
        }
      }
      if (!inventario.contains(molduraEquipada)) {
        throw StateError('Moldura não adquirida.');
      }
      if (conta != 'visitante' &&
          (nome.trim() != atuais['nome'] ||
              avatar != atuais['avatar'] ||
              molduraEquipada != atuais['molduraEquipada'])) {
        await _enfileirar(tx, conta, 'profile', {
          'name': nome.trim(),
          'avatar': avatar,
          'frame': molduraEquipada,
        });
      }
      // Totais são derivados de corridas e compras, nunca de um snapshot da UI.
      atuais.addAll({
        'crystals': saldo,
        'nome': nome.trim(),
        'avatar': avatar,
        'molduraEquipada': molduraEquipada,
        'moldurasCompradas': inventario,
      });
      await _gravar(tx, conta, atuais);
    });
    aoSalvar?.call();
  }

  static Future<void> salvarCorrida({
    required String id,
    required double distanciaKm,
    required int segundosTotais,
    required String paceMedio,
    required List<Map<String, double>> rota,
    bool usarBoost = false,
    Map<String, dynamic>? atividade,
    DateTime? concluidaEm,
    DateTime? iniciadaEm,
  }) async {
    if (id.isEmpty ||
        id.length > 80 ||
        !distanciaKm.isFinite ||
        distanciaKm <= 0 ||
        distanciaKm >= 1000 ||
        segundosTotais <= 0 ||
        segundosTotais > 604800) {
      throw ArgumentError('O treino precisa ter distância e tempo válidos.');
    }
    final cycling = atividade?['activity_type'] == 'cycle';
    final motivo = cycling
        ? null
        : AntiCheatCorrida.validarMedia(distanciaKm, segundosTotais);
    if (motivo != null) throw ArgumentError(motivo);
    final conta = _conta;
    final db = await _banco();
    await db.transaction((tx) async {
      final dados = await _ler(tx, conta);
      final existente = await tx.query(
        'corridas',
        where: 'conta = ? AND id = ?',
        whereArgs: [conta, id],
      );
      if (existente.isNotEmpty) {
        final anterior = jsonDecode(existente.single['dados'] as String) as Map;
        if (anterior['distanciaKm'] != distanciaKm ||
            (anterior['boostSolicitado'] == true) != usarBoost ||
            anterior['segundosTotais'] != segundosTotais ||
            jsonEncode(anterior['rota']) != jsonEncode(rota)) {
          throw ArgumentError('O identificador já pertence a outro treino.');
        }
        return;
      }
      final corrida = <String, dynamic>{
        if (usarBoost) 'boostSolicitado': true,
        'id': id,
        if (atividade != null) 'atividade': atividade,
        'data': (concluidaEm ?? DateTime.now()).toUtc().toIso8601String(),
        'offsetMinutos':
            (concluidaEm ?? DateTime.now()).timeZoneOffset.inMinutes,
        if (iniciadaEm != null)
          'iniciadaEm': iniciadaEm.toUtc().toIso8601String(),
        'distanciaKm': distanciaKm,
        'segundosTotais': segundosTotais,
        'paceMedio': paceMedio,
        'rota': rota,
      };
      await tx.insert('corridas', {
        'conta': conta,
        'id': id,
        'dados': jsonEncode(corrida),
      });
      if (conta != 'visitante') {
        if (!cycling) await _enfileirar(tx, conta, 'run', corrida);
        if (atividade != null) {
          await _enfileirar(tx, conta, 'activity', {
            'id': id,
            'details': atividade,
            'km': distanciaKm,
            'seconds': segundosTotais,
            'route': rota,
            'recorded_at': (concluidaEm ?? DateTime.now()).toIso8601String(),
          });
        }
      }
      if (!cycling) _recompensar(dados, distanciaKm);
      await _gravar(tx, conta, dados);
    });
    aoSalvar?.call();
  }

  static Future<List<Map<String, dynamic>>> carregarCorridas() async {
    final conta = _conta;
    final db = await _banco();
    return db.transaction((tx) async {
      await _ler(tx, conta);
      final rows = await tx.query(
        'corridas',
        where: 'conta = ?',
        whereArgs: [conta],
        orderBy: "json_extract(dados, '\$.data') DESC, id DESC",
      );
      return rows
          .map(
            (row) => Map<String, dynamic>.from(
              jsonDecode(row['dados'] as String) as Map,
            ),
          )
          .toList();
    });
  }

  static Future<void> _criarFila(DatabaseExecutor db) async {
    await db.execute(
      'CREATE TABLE sync_fila (seq INTEGER PRIMARY KEY AUTOINCREMENT, conta TEXT NOT NULL, id TEXT NOT NULL, tipo TEXT NOT NULL, chave TEXT NOT NULL, dados TEXT NOT NULL, erro TEXT, UNIQUE(conta, tipo, chave))',
    );
    await db.execute('CREATE INDEX sync_conta ON sync_fila(conta, seq)');
    await db.execute(
      'CREATE TABLE sync_backups (conta TEXT PRIMARY KEY, dados TEXT NOT NULL)',
    );
  }

  static Future<void> _enfileirar(
    DatabaseExecutor db,
    String conta,
    String tipo,
    Map<String, dynamic> dados,
  ) async {
    final id = const Uuid().v4();
    await db.insert('sync_fila', {
      'conta': conta,
      'id': id,
      'tipo': tipo,
      'chave': tipo == 'run' ? dados['id'] : id,
      'dados': jsonEncode(dados),
    });
  }

  /// Cada quilômetro completo do treino concede 50 moedas. Frações não acumulam.
  static int moedasPorKm(double km) =>
      km.isFinite && km > 0 ? km.floor() * 50 : 0;

  static void _recompensar(Map<String, dynamic> dados, double km) {
    dados['kmTotal'] = (dados['kmTotal'] as num).toDouble() + km;
    dados['corridas'] = (dados['corridas'] as int) + 1;
    dados['moedas'] = (dados['moedas'] as int) + moedasPorKm(km);
    var xp = (dados['xp'] as int) + 180;
    var nivel = dados['nivel'] as int;
    while (xp >= 500 && nivel < 99) {
      xp -= 500;
      nivel++;
    }
    dados['xp'] = xp;
    dados['nivel'] = nivel;
  }

  static Future<List<Map<String, Object?>>> operacoesPendentes() async {
    final conta = _conta;
    final db = await _banco();
    return db.query(
      'sync_fila',
      where: 'conta = ?',
      whereArgs: [conta],
      orderBy: 'seq',
    );
  }

  /// Coalesce chamadas simultâneas por conta. Erros de rede mantêm a fila em disco.
  static Future<void> sincronizar() async {
    final conta = _conta;
    final repo = remoto;
    if (conta == 'visitante' || repo == null) {
      estadoSync.value = EstadoSincronizacao(conta: conta);
      return;
    }
    if (_excluindo.contains(conta)) return;
    final existente = _sincronizacoes[conta];
    if (existente != null) return existente;
    final tarefa = _executarSync(conta, repo);
    _sincronizacoes[conta] = tarefa;
    try {
      await tarefa;
    } finally {
      _sincronizacoes.remove(conta);
    }
  }

  static Future<void> _executarSync(
    String conta,
    RepositorioSincronizacao repo,
  ) async {
    void conferir() {
      if (_excluindo.contains(conta) ||
          _conta != conta ||
          repo.usuarioAtual != conta ||
          remoto != repo) {
        throw StateError('A conta mudou durante a sincronização.');
      }
    }

    void publicar(EstadoSincronizacao estado) {
      if (_conta == conta) estadoSync.value = estado;
    }

    publicar(EstadoSincronizacao(conta: conta, sincronizando: true));
    try {
      conferir();
      final db = await _banco();
      // Limite por ciclo evita monopolizar o processo se houver um histórico enorme.
      for (var i = 0; i < 200; i++) {
        conferir();
        final fila = await db.query(
          'sync_fila',
          where: 'conta = ? AND erro IS NULL',
          whereArgs: [conta],
          orderBy: 'seq',
          limit: 1,
        );
        if (fila.isEmpty) break;
        final op = fila.single;
        try {
          await repo.enviar(
            conta,
            op['tipo'] as String,
            op['id'] as String,
            Map<String, dynamic>.from(jsonDecode(op['dados'] as String) as Map),
          );
          conferir();
          // Removida somente após confirmação. Timeout após commit será repetido com o mesmo ID.
          await db.delete(
            'sync_fila',
            where: 'conta = ? AND seq = ?',
            whereArgs: [conta, op['seq']],
          );
        } on OperacaoRejeitada catch (erro) {
          conferir();
          await db.update(
            'sync_fila',
            {'erro': erro.mensagem},
            where: 'conta = ? AND seq = ?',
            whereArgs: [conta, op['seq']],
          );
        }
      }
      conferir();
      final snapshot = await repo.recuperar();
      conferir();
      await db.transaction((tx) async {
        await _ler(tx, conta);
        final dados = Map<String, dynamic>.from(
          jsonDecode(jsonEncode(snapshot.perfil)) as Map,
        );
        dados.putIfAbsent('crystals', () => 0);
        final idsRemotos = snapshot.corridas.map((r) => r['id']).toSet();
        for (final remoteRun in snapshot.corridas) {
          final r = Map<String, dynamic>.from(remoteRun);
          final local = await tx.query(
            'corridas',
            where: 'conta = ? AND id = ?',
            whereArgs: [conta, r['id']],
          );
          if (local.isNotEmpty) {
            final old = jsonDecode(local.single['dados'] as String) as Map;
            if (old['atividade'] != null && r['atividade'] == null) {
              r['atividade'] = old['atividade'];
            }
          }

          await tx.insert('corridas', {
            'conta': conta,
            'id': r['id'],
            'dados': jsonEncode(r),
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        // Reaplica operações criadas enquanto a leitura remota estava em andamento.
        final pendentes = await tx.query(
          'sync_fila',
          where: 'conta = ? AND erro IS NULL',
          whereArgs: [conta],
          orderBy: 'seq',
        );
        for (final op in pendentes) {
          final payload = Map<String, dynamic>.from(
            jsonDecode(op['dados'] as String) as Map,
          );
          switch (op['tipo']) {
            case 'run':
              if (!idsRemotos.contains(payload['id'])) {
                _recompensar(dados, (payload['distanciaKm'] as num).toDouble());
              }
            case 'buy_frame':
              final frames = List<String>.from(
                dados['moldurasCompradas'] as List,
              );
              final frame = payload['frame'] as String;
              if (!frames.contains(frame)) {
                final preco =
                    (payload['expected_price'] as num?)?.toInt() ??
                    catalogoPrecos[frame];
                if (payload['currency'] == 'crystals' &&
                    preco != null &&
                    (dados['crystals'] as num? ?? 0) >= preco) {
                  dados['crystals'] =
                      (dados['crystals'] as num? ?? 0).toInt() - preco;
                  frames.add(frame);
                  dados['moldurasCompradas'] = frames;
                }
              }
            case 'profile':
              dados['nome'] = payload['name'];
              dados['avatar'] = payload['avatar'];
              if ((dados['moldurasCompradas'] as List).contains(
                payload['frame'],
              )) {
                dados['molduraEquipada'] = payload['frame'];
              }
          }
        }
        await _gravar(tx, conta, dados);
      });
      conferir();
      final fila = await db.query(
        'sync_fila',
        where: 'conta = ?',
        whereArgs: [conta],
      );
      final rejeitados = fila.where((op) => op['erro'] != null).length;
      publicar(
        EstadoSincronizacao(
          conta: conta,
          pendentes: fila.length - rejeitados,
          rejeitados: rejeitados,
          ultimaSincronizacao: DateTime.now(),
        ),
      );
    } catch (erro) {
      if (_conta != conta) return;
      var pendentes = 0;
      var rejeitados = 0;
      try {
        final db = await _banco();
        final fila = await db.query(
          'sync_fila',
          where: 'conta = ?',
          whereArgs: [conta],
        );
        rejeitados = fila.where((op) => op['erro'] != null).length;
        pendentes = fila.length - rejeitados;
      } catch (_) {
        /* Mantém o erro original sem descartar dados. */
      }
      publicar(
        EstadoSincronizacao(
          conta: conta,
          pendentes: pendentes,
          rejeitados: rejeitados,
          aviso:
              'Sem sincronização no momento. Seus dados continuam salvos neste aparelho.',
        ),
      );
      debugPrint('Sincronização Strider: ${erro.runtimeType}');
    }
  }

  /// Mantém os dados locais se o servidor recusar a exclusão. Não toca em outras contas.
  static Future<void> excluirConta({
    required String conta,
    required Future<void> Function() excluirRemoto,
  }) async {
    if (conta == 'visitante' || conta != _conta || !_excluindo.add(conta)) {
      throw StateError('Conta inválida para exclusão.');
    }
    try {
      final sync = _sincronizacoes[conta];
      if (sync != null) await sync;
      if (conta != _conta) throw StateError('A conta mudou.');
      await excluirRemoto();
      final db = await _banco();
      await db.transaction((tx) async {
        for (final tabela in [
          'sync_fila',
          'sync_backups',
          'corridas',
          'estados',
        ]) {
          await tx.delete(tabela, where: 'conta = ?', whereArgs: [conta]);
        }
      });
      if (_conta == conta) estadoSync.value = const EstadoSincronizacao();
    } finally {
      _excluindo.remove(conta);
    }
  }

  static Future<void> fechar() async {
    final abertura = _abertura;
    _abertura = null;
    if (abertura != null) await (await abertura).close();
  }
}

class EstadoSincronizacao {
  final String conta;
  final bool sincronizando;
  final int pendentes;
  final int rejeitados;
  final String? aviso;
  final DateTime? ultimaSincronizacao;
  const EstadoSincronizacao({
    this.conta = 'visitante',
    this.sincronizando = false,
    this.pendentes = 0,
    this.rejeitados = 0,
    this.aviso,
    this.ultimaSincronizacao,
  });
}
