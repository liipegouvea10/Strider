import 'package:supabase_flutter/supabase_flutter.dart';
import 'servico_armazenamento.dart';

class ServicoClimaCorrida {
  /// Live observations only: never substitutes today's weather for an offline
  /// historical run. Missing key, network or quota cannot prevent a run save.
  static Future<void> observar({
    required String runId,
    required String fase,
    required double latitude,
    required double longitude,
  }) async {
    if (ServicoArmazenamento.contaAtual == 'visitante') return;
    try {
      await Supabase.instance.client.functions
          .invoke(
            'strider-weather',
            body: {
              'run_id': runId,
              'phase': fase,
              'lat': (latitude * 50).round() / 50,
              'lon': (longitude * 50).round() / 50,
            },
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      /* Weather is optional; no fabricated medal on failure. */
    }
  }
}
