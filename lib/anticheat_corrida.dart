/// Conservative evidence accumulator: one GPS jump never condemns a runner.
class AntiCheatCorrida {
  double altaMetros = 0,
      altaSegundos = 0,
      veiculoMetros = 0,
      veiculoSegundos = 0;
  String? motivo;
  static String? validarMedia(double km, int segundos) {
    if (!km.isFinite || km < 0 || segundos <= 0) {
      return 'Atividade inválida: distância ou tempo inválidos.';
    }
    return km * 3600 / segundos > 22
        ? 'Atividade Inválida (Velocidade incompatível com corrida humana).'
        : null;
  }

  bool segmento(double metros, double segundos, {bool veiculo = false}) {
    if (segundos <= 0 || !metros.isFinite || metros < 0) return false;
    final kmh = metros / segundos * 3.6;
    if (kmh > 22) {
      altaMetros += metros;
      altaSegundos += segundos;
    } else {
      altaMetros = 0;
      altaSegundos = 0;
    }
    if (veiculo && kmh > 10) {
      veiculoMetros += metros;
      veiculoSegundos += segundos;
    } else {
      veiculoMetros = 0;
      veiculoSegundos = 0;
    }
    if (veiculoMetros >= 150 && veiculoSegundos >= 30) {
      motivo =
          'Detectamos movimento em veículo. O Strider pontua apenas atividades físicas reais (corrida e caminhada).';
    }
    if (altaMetros >= 400 && altaSegundos >= 60) {
      motivo ??=
          'Atividade Inválida (Velocidade incompatível com corrida humana).';
    }
    // Ignore isolated implausible fixes without moving the last trusted anchor.
    return kmh <= 45;
  }
}
