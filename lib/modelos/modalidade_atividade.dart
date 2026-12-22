import 'package:flutter/material.dart';

enum ModalidadeAtividade {
  corrida('run', 'Corrida', 'INICIAR CORRIDA', Icons.directions_run_rounded),
  // Mantém a leitura de atividades e sessões já gravadas como caminhada.
  caminhada(
    'walk',
    'Caminhada',
    'INICIAR CAMINHADA',
    Icons.directions_walk_rounded,
  ),
  ciclismo(
    'cycle',
    'Ciclismo',
    'INICIAR PEDALADA',
    Icons.directions_bike_rounded,
  );

  const ModalidadeAtividade(this.id, this.nome, this.iniciar, this.icone);

  final String id, nome, iniciar;
  final IconData icone;

  bool get pontuaCorrida => this == corrida;
  bool get usaVelocidade => this == ciclismo;
  String get tituloFrequencia =>
      usaVelocidade ? 'Velocidade média' : 'Ritmo médio';

  static ModalidadeAtividade de(Object? id) => switch (id) {
    'walk' => caminhada,
    'cycle' => ciclismo,
    _ => corrida,
  };

  static ModalidadeAtividade doRegistro(Map registro) => de(
    (registro['atividade'] as Map?)?['activity_type'] ??
        registro['activity_type'],
  );

  static num segundosEmMovimento(Map registro, num tempo) {
    final segundos =
        (registro['atividade'] as Map?)?['moving_seconds'] ??
        registro['moving_seconds'];
    return segundos is num &&
            segundos.isFinite &&
            segundos > 0 &&
            segundos <= tempo
        ? segundos
        : tempo;
  }

  String ritmoOuVelocidade(num km, num segundos) {
    if (km <= 0 || segundos <= 0 || !km.isFinite || !segundos.isFinite) {
      return '—';
    }
    if (usaVelocidade) {
      return '${(km * 3600 / segundos).toStringAsFixed(1)} km/h';
    }
    final duracao = (segundos / km).round();
    return '${duracao ~/ 60}:${(duracao % 60).toString().padLeft(2, '0')} /km';
  }
}
