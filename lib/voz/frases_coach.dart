/// Pure formatting shared by the coach's lifecycle and kilometre announcements.
String tempoFalado(int total, {String idioma = 'pt'}) {
  final segundos = total.clamp(0, 2147483647);
  final minutos = segundos ~/ 60, resto = segundos % 60;
  final parts = <String>[];
  if (minutos > 0) {
    final minuto = idioma == 'en'
        ? (minutos == 1 ? 'minute' : 'minutes')
        : (minutos == 1 ? 'minuto' : 'minutos');
    parts.add('$minutos $minuto');
  }
  if (resto > 0 || parts.isEmpty) {
    final segundo = idioma == 'en'
        ? (resto == 1 ? 'second' : 'seconds')
        : (resto == 1 ? 'segundo' : 'segundos');
    parts.add('$resto $segundo');
  }
  return parts.join(switch (idioma) {
    'en' => ' and ',
    'es' => ' y ',
    _ => ' e ',
  });
}

String anuncioQuilometro(
  int marco,
  double km,
  int segundos, {
  String idioma = 'pt',
}) {
  final ritmo = tempoFalado((segundos / km).round(), idioma: idioma);
  final decimal = km.toStringAsFixed(2);
  final virgula = decimal.replaceAll('.', ',');
  return switch (idioma) {
    'en' =>
      'Kilometer $marco. Total distance, $decimal ${km == 1 ? 'kilometer' : 'kilometers'}. Average pace, $ritmo per kilometer.',
    'es' =>
      'Kilómetro $marco. Distancia total, $virgula ${km == 1 ? 'kilómetro' : 'kilómetros'}. Ritmo medio, $ritmo por kilómetro.',
    _ =>
      'Quilômetro $marco. Distância total, $virgula ${km == 1 ? 'quilômetro' : 'quilômetros'}. Ritmo médio, $ritmo por quilômetro.',
  };
}

/// Progress is consumed even while muted. GPS oscillation never repeats a marker.
class MarcosCoach {
  int ultimo = 0;
  List<int> atualizar(double km) {
    if (!km.isFinite || km < 0 || km > 1000) return const [];
    final atual = km.floor();
    if (atual <= ultimo) return const [];
    final novos = [for (var n = ultimo + 1; n <= atual; n++) n];
    ultimo = atual;
    return novos;
  }
}
