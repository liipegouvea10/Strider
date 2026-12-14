import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'modelos/modelo_trofeu.dart';

/// Cache de apresentação por conta. Nunca concede troféus, XP ou moedas.
class ConquistasRecentes extends ChangeNotifier {
  ConquistasRecentes(this.conta);
  static final _contas = <String, ConquistasRecentes>{};
  static ConquistasRecentes para(String conta) =>
      _contas.putIfAbsent(conta, () => ConquistasRecentes(conta));
  final String conta;
  Set<String>? _conhecidos;
  final List<Map<String, dynamic>> _recentes = [], _pendentes = [];
  Future<void>? _carga;
  Future<void> _fila = Future.value();
  String get _key => 'strider_feedback_conquistas_$conta';
  List<Map<String, dynamic>> get recentes => List.unmodifiable(
    _recentes.where((e) {
      if (!trofeuAtivo(e)) return false;
      final date = DateTime.tryParse(e['detectadoEm'] as String? ?? '');
      return date != null && DateTime.now().difference(date).inDays < 7;
    }),
  );
  List<Map<String, dynamic>> get pendentes =>
      List.unmodifiable(_pendentes.where(trofeuAtivo));
  Set<String> get idsRecentes => recentes.map((e) => e['id'] as String).toSet();
  Future<void> carregar() => _carga ??= _ler();
  Future<void> _ler() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      if (raw == null) return;
      final data = jsonDecode(raw) as Map;
      _conhecidos = Set<String>.from(data['conhecidos'] as List);
      _recentes.addAll(
        (data['recentes'] as List).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      );
      _pendentes.addAll(
        (data['pendentes'] as List).map(
          (e) => Map<String, dynamic>.from(e as Map),
        ),
      );
      notifyListeners();
    } catch (_) {
      /* Cache inválido não interfere no treino nem nos troféus do servidor. */
    }
  }

  Future<void> _guardar() async {
    await (await SharedPreferences.getInstance()).setString(
      _key,
      jsonEncode({
        'conhecidos': _conhecidos?.toList() ?? [],
        'recentes': _recentes,
        'pendentes': _pendentes,
      }),
    );
  }

  Future<void> registrar(
    List<Map<String, dynamic>> items, {
    bool silencioso = false,
  }) {
    final task = _fila.then((_) async {
      await carregar();
      final unlocked = items
          .where(
            (e) => e['unlocked'] == true && e['id'] is String && trofeuAtivo(e),
          )
          .toList();
      if (_conhecidos == null) {
        // Primeira consulta vira baseline; não comemora todo o histórico antigo.
        _conhecidos = unlocked.map((e) => e['id'] as String).toSet();
        await _guardar();
        return;
      }
      var mudou = false;
      for (final item in unlocked) {
        if (!_conhecidos!.add(item['id'] as String)) continue;
        mudou = true;
        if (silencioso) continue;
        final record = Map<String, dynamic>.from(item)
          ..['detectadoEm'] = DateTime.now().toUtc().toIso8601String();
        _recentes.insert(0, record);
        _pendentes.add(record);
        mudou = true;
      }
      if (_recentes.length > 20) _recentes.removeRange(20, _recentes.length);
      if (mudou) {
        await _guardar();
        notifyListeners();
      }
    });
    _fila = task.catchError((_) {});
    return task;
  }

  Future<void> confirmar(Set<String> ids) {
    final task = _fila.then((_) async {
      await carregar();
      _pendentes.removeWhere((e) => ids.contains(e['id']));
      await _guardar();
      notifyListeners();
    });
    _fila = task.catchError((_) {});
    return task;
  }
}
