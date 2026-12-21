import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'modelo_planilha.dart';
import '../servico_armazenamento.dart';

class ServicoPlanilhas {
  ServicoPlanilhas(this.conta);
  final String conta;
  static final _filas = <String, Future<void>>{};
  String get _chave => 'strider.planilhas.$conta';
  String get _chaveAcesso => '$_chave.acesso';
  SupabaseClient get _client => Supabase.instance.client;
  bool get _mesmaConta =>
      conta != 'visitante' && _client.auth.currentUser?.id == conta;

  Future<T> _serial<T>(Future<T> Function() acao) {
    final atual = (_filas[conta] ?? Future<void>.value()).then((_) => acao());
    final fim = atual.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    _filas[conta] = fim;
    unawaited(
      fim.then((_) {
        if (identical(_filas[conta], fim)) _filas.remove(conta);
      }),
    );
    return atual;
  }

  Future<bool?> verificarAcesso() async {
    if (!_mesmaConta) return false;
    final prefs = await SharedPreferences.getInstance();
    try {
      final acesso = await _client
          .rpc('strider_training_access')
          .timeout(const Duration(seconds: 8));
      if (!_mesmaConta) return false;
      await prefs.setBool(_chaveAcesso, acesso == true);
      return acesso == true;
    } catch (_) {
      if (!_mesmaConta) return false;
      return prefs.getBool(_chaveAcesso) == true ? true : null;
    }
  }

  Map<String, ({PlanoTreino plano, bool pendente})> _ler(
    SharedPreferences prefs,
  ) {
    final dados = prefs.getString(_chave);
    if (dados == null) return {};
    return {
      for (final registro in jsonDecode(dados) as List)
        registro['plan']['id'] as String: (
          plano: PlanoTreino.fromMap(registro['plan'] as Map),
          pendente: registro['pending'] == true,
        ),
    };
  }

  Future<void> _gravar(
    SharedPreferences prefs,
    Map<String, ({PlanoTreino plano, bool pendente})> planos,
  ) async {
    if (!await prefs.setString(
      _chave,
      jsonEncode([
        for (final p in planos.values)
          {'plan': p.plano.toMap(), 'pending': p.pendente},
      ]),
    )) {
      throw StateError('Não foi possível salvar a planilha neste aparelho.');
    }
  }

  Future<List<PlanoTreino>> listar({bool apenasLocal = false}) => _serial(
    () async {
      if (!_mesmaConta) return [];
      final prefs = await SharedPreferences.getInstance();
      final local = _ler(prefs);
      if (local.isNotEmpty && ServicoArmazenamento.contaAtual == conta) {
        final corridas = await ServicoArmazenamento.carregarCorridas();
        if (!_mesmaConta) return [];
        final guiadas = {
          for (final c in corridas)
            if (c['training_id'] is String) c['training_id'] as String: c,
        };
        var alterou = false;
        for (final (id, registro) in local.entries.toList().map(
          (e) => (e.key, e.value),
        )) {
          for (final treino in registro.plano.treinos) {
            final corrida = guiadas[treino.id];
            if (corrida == null || treino.iniciado) continue;
            final idCorrida = corrida['id'] as String;
            if (registro.plano.treinos.any((t) => t.atividadeId == idCorrida)) {
              continue;
            }
            treino
              ..atividadeId = idCorrida
              ..segundos = corrida['segundosTotais'] as int?
              ..km = (corrida['distanciaKm'] as num?)?.toDouble()
              ..concluidas = corrida['training_steps'] as int?;
            local[id] = (plano: registro.plano, pendente: true);
            alterou = true;
          }
        }
        if (alterou) await _gravar(prefs, local);
      }
      if (!apenasLocal) {
        try {
          for (final p in local.values.where((p) => p.pendente).toList()) {
            await _enviar(p.plano);
            local[p.plano.id] = (plano: p.plano, pendente: false);
            await _gravar(prefs, local);
          }
          final remotos = await _client
              .rpc('strider_training_plans')
              .timeout(const Duration(seconds: 6));
          if (!_mesmaConta) return [];
          final novos = {
            for (final raw in remotos as List)
              (raw as Map)['id'] as String: (
                plano: PlanoTreino.fromMap(raw),
                pendente: false,
              ),
          };
          await _gravar(prefs, novos);
          return novos.values.map((p) => p.plano).toList();
        } catch (_) {
          // A fila local continua disponível para tentar novamente.
        }
      }
      return _mesmaConta ? local.values.map((p) => p.plano).toList() : [];
    },
  );

  Future<void> limparDadosLocais() => _serial(() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_chave);
    await prefs.remove(_chaveAcesso);
  });

  Future<void> retomarPendencias() async {
    if (!_mesmaConta || _filas.containsKey(conta)) return;
    final prefs = await SharedPreferences.getInstance();
    if (_ler(prefs).values.any((p) => p.pendente)) await listar();
  }

  Future<void> registrarResultado(Map<String, dynamic> resultado) async {
    final id = resultado['idCorrida'];
    if (id is! String || resultado['training_id'] is! String) return;
    final locais = await listar();
    for (final plano in locais.isEmpty ? await listar() : locais) {
      final treino = plano.treinos
          .where((t) => t.id == resultado['training_id'])
          .firstOrNull;
      if (treino == null ||
          treino.iniciado ||
          plano.treinos.any((t) => t.atividadeId == id)) {
        continue;
      }
      treino
        ..atividadeId = id
        ..segundos = resultado['training_seconds'] as int?
        ..km = (resultado['km'] as num?)?.toDouble()
        ..concluidas = resultado['training_steps'] as int?;
      await salvar(plano);
      return;
    }
  }

  Future<bool> salvar(PlanoTreino plano) {
    // O chamador pode continuar editando o modelo enquanto a sincronização espera.
    final snapshot = PlanoTreino.fromMap(plano.toMap());
    return _serial(() async {
      if (!_mesmaConta) return false;
      final prefs = await SharedPreferences.getInstance();
      final local = _ler(prefs);
      local[snapshot.id] = (plano: snapshot, pendente: true);
      await _gravar(prefs, local);
      try {
        for (final p in local.values.where((p) => p.pendente).toList()) {
          await _enviar(p.plano);
          local[p.plano.id] = (plano: p.plano, pendente: false);
          await _gravar(prefs, local);
        }
        return true;
      } catch (_) {
        return false;
      }
    });
  }

  Future<void> _enviar(PlanoTreino plano) async {
    if (!_mesmaConta) throw StateError('A conta mudou.');
    await _client
        .rpc(
          'strider_save_training_plan',
          params: {'p_plan': plano.toMap(), 'p_user': conta},
        )
        .timeout(const Duration(seconds: 7));
  }
}
