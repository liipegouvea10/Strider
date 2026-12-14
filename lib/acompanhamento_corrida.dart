import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Presentation only; the existing Geolocator stream remains responsible for GPS.
class AcompanhamentoCorrida {
  static const channel = MethodChannel('strider/location_permissions');
  static final retorno = ValueNotifier<int>(0);
  static Future<void> _fila = Future.value();
  static String? _id;
  static DateTime? _ultima;
  static bool? _pausada;
  static void preparar() {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'openRun') solicitarRetorno();
    });
  }

  static void solicitarRetorno() {
    if (_id != null) retorno.value++;
  }

  static void iniciar(String id) {
    _id = id;
    _ultima = null;
    _pausada = null;
  }

  static Future<void> _serial(Future<void> Function() task) {
    final next = _fila.then((_) async {
      try {
        await task();
      } catch (_) {
        /* Display failures never interrupt GPS or saving. */
      }
    });
    _fila = next;
    return next;
  }

  static Future<void> atualizar({
    required int segundos,
    required double km,
    bool pausada = false,
    bool inicio = false,
  }) {
    final id = _id;
    if (id == null) return Future.value();
    final now = DateTime.now();
    if (!inicio &&
        _pausada == pausada &&
        _ultima != null &&
        now.difference(_ultima!) < const Duration(seconds: 5)) {
      return Future.value();
    }
    _ultima = now;
    _pausada = pausada;
    final s = segundos < 0 ? 0 : segundos;
    final distancia = km.isFinite && km >= 0 ? km : 0.0;
    final paceSeconds = s > 0 && distancia > .001 ? (s / distancia).round() : 0;
    final pace = paceSeconds > 0
        ? '${paceSeconds ~/ 60}:${(paceSeconds % 60).toString().padLeft(2, '0')}'
        : null;
    return _serial(() async {
      if (_id != id) return;
      await channel.invokeMethod<void>('updateRun', {
        'runId': id,
        'seconds': s,
        'distanceKm': distancia,
        'pace': pace,
        'paused': pausada,
        'start': inicio,
      });
    });
  }

  static Future<void> encerrar() {
    final id = _id;
    _id = null;
    if (id == null) return Future.value();
    return _serial(() => channel.invokeMethod<void>('endRun', {'runId': id}));
  }
}
