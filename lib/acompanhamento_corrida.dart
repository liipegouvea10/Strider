import 'package:flutter/services.dart';

class AcompanhamentoCorrida {
  static const channel = MethodChannel('strider/location_permissions');
  static Future<void> atualizar(
    String tempo,
    String distancia,
    String pace,
  ) async {
    try {
      await channel.invokeMethod<void>('updateRun', {
        'text': 'Tempo: $tempo • Distância: $distancia km • Pace: $pace/km',
      });
    } catch (_) {
      /* GPS remains independent of display. */
    }
  }

  static Future<void> encerrar() async {
    try {
      await channel.invokeMethod<void>('endRun');
    } catch (_) {}
  }
}
