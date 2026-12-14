import 'dart:math' as math;

/// Segmentos aceitos pelo GPS, em metros e milissegundos de tempo ativo.
class ParciaisCorrida {
  final List<Map<String, num?>> _fechadas = [];
  final List<num> _ritmos = [];
  double _metros = 0, _ms = 0, _elev = 0, _janelaM = 0, _janelaMs = 0;
  bool _temElev = true;
  int _ultimoMs = 0;
  double? _altitude;
  ParciaisCorrida();

  ParciaisCorrida.restaurar(Map<String, dynamic> dados) {
    _fechadas.addAll(
      (dados['fechadas'] as List).map(
        (linha) => Map<String, num?>.from(linha as Map),
      ),
    );
    _ritmos.addAll(List<num>.from(dados['ritmos'] as List));
    _metros = (dados['metros'] as num).toDouble();
    _ms = (dados['ms'] as num).toDouble();
    _elev = (dados['elev'] as num).toDouble();
    _janelaM = (dados['janela_m'] as num).toDouble();
    _janelaMs = (dados['janela_ms'] as num).toDouble();
    _temElev = dados['tem_elev'] == true;
    _ultimoMs = dados['ultimo_ms'] as int;
  }

  Map<String, dynamic> checkpoint() => {
    'fechadas': _fechadas
        .map((linha) => Map<String, num?>.from(linha))
        .toList(),
    'ritmos': List.of(_ritmos),
    'metros': _metros,
    'ms': _ms,
    'elev': _elev,
    'janela_m': _janelaM,
    'janela_ms': _janelaMs,
    'tem_elev': _temElev,
    'ultimo_ms': _ultimoMs,
  };
  void referencia(double? altitude) {
    _altitude = altitude;
  }

  void registrar(double metros, int tempoMs, double? altitude) {
    final delta = altitude == null || _altitude == null
        ? null
        : altitude - _altitude!;
    _altitude = altitude;
    if (metros <= 0 || !metros.isFinite || tempoMs < _ultimoMs) return;
    final dt = tempoMs - _ultimoMs;
    _ultimoMs = tempoMs;
    double resto = metros;
    while (resto > 1e-7) {
      final parte = math.min(resto, 1000 - _metros);
      _metros += parte;
      _ms += dt * parte / metros;
      if (delta == null) {
        _temElev = false;
      } else {
        _elev += delta * parte / metros;
      }
      if (_metros >= 999.999999) {
        _fechadas.add(_linha(_metros, _ms));
        _metros = 0;
        _ms = 0;
        _elev = 0;
        _temElev = true;
      }
      resto -= parte;
    }
    _janelaM += metros;
    _janelaMs += dt;
    if (_janelaM >= 50) {
      _ritmos.add(_janelaMs / _janelaM);
      _janelaM = 0;
      _janelaMs = 0;
    }
  }

  Map<String, num?> _linha(double m, double ms) => {
    'm': m,
    's': ms / 1000,
    'e': _temElev ? _elev : null,
  };
  Map<String, dynamic> resumo(int fimMs) {
    final extra = math.max(0, fimMs - _ultimoMs);
    final linhas = [for (final l in _fechadas) Map<String, num?>.from(l)];
    if (_metros > 1e-6) {
      linhas.add(_linha(_metros, _ms + extra));
    } else if (linhas.isNotEmpty) {
      linhas.last['s'] = linhas.last['s']! + extra / 1000;
    }
    final serie = [
      ..._ritmos,
      if (_janelaM > 0) (_janelaMs + extra) / _janelaM,
    ];
    final passo = math.max(1, (serie.length / 300).ceil());
    return {
      'splits': linhas,
      'pace_series': [
        for (var i = 0; i < serie.length; i += passo)
          serie.skip(i).take(passo).reduce((a, b) => a + b) /
              math.min(passo, serie.length - i),
      ],
    };
  }
}
