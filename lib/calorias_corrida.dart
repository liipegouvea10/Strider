import 'modelos/dados_fisicos.dart';

/// Gross energy estimate, not active-only calories. No invented age multiplier.
/// Sources: pacompendium.com/running and /older-adult-compendium (2024).
class CaloriasCorrida {
  double _kcal = 0;
  int _ultimoSegundo = 0;
  double get kcal => _kcal;
  void restaurar(double kcal, int segundo) {
    _kcal = kcal;
    _ultimoSegundo = segundo;
  }

  void reiniciar() {
    _kcal = 0;
    _ultimoSegundo = 0;
  }

  static double metAdulto(double kmh) {
    if (!kmh.isFinite || kmh <= 0) return 0;
    // Nearest lower published running-speed anchor; slower locomotion is
    // approximated by walking intensities, not running at zero speed.
    if (kmh < 3.2) return 2.3;
    if (kmh < 4.8) return 3;
    if (kmh < 6.4) return 3.8;
    const anchors = [
      (6.4, 6.5),
      (6.92, 7.8),
      (8.05, 8.5),
      (8.85, 9.0),
      (9.66, 9.3),
      (10.78, 10.5),
      (11.27, 11.0),
      (12.07, 11.8),
      (12.87, 12.0),
      (13.84, 12.5),
      (14.48, 13.0),
      (14.97, 14.8),
      (17.70, 16.8),
      (19.31, 18.5),
      (20.92, 19.8),
      (22.53, 23.0),
    ];
    var met = 6.5;
    for (final a in anchors) {
      if (kmh < a.$1) break;
      met = a.$2;
    }
    return met;
  }

  static double? taxaKcalMin(DadosFisicos perfil, double kmh) {
    if (!perfil.valido || perfil.idade < 19 || !kmh.isFinite || kmh <= 0) {
      return null;
    }
    // The older-adult compendium has two running anchors. Linear
    // interpolation is our approximation only inside that measured interval.
    // Outside it, use the general standard estimate, not extrapolated MET60.
    if (perfil.idade >= 60 && kmh >= 5.7936384 && kmh <= 11.265408) {
      final fraction = (kmh - 5.7936384) / (11.265408 - 5.7936384);
      final met60 = 8.5 + (15.8 - 8.5) * fraction;
      return met60 * 2.7 * perfil.pesoKg / 200;
    }
    return metAdulto(kmh) * 3.5 * perfil.pesoKg / 200;
  }

  void atualizar({
    required int segundosAtivos,
    required double distanciaKm,
    required DadosFisicos? perfil,
  }) {
    if (segundosAtivos <= _ultimoSegundo) return;
    final delta = segundosAtivos - _ultimoSegundo;
    _ultimoSegundo = segundosAtivos;
    if (perfil == null || !distanciaKm.isFinite || distanciaKm <= 0) return;
    final rate = taxaKcalMin(perfil, distanciaKm / segundosAtivos * 3600);
    if (rate != null && rate.isFinite && rate >= 0) _kcal += rate * delta / 60;
  }
}
