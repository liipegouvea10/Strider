import 'dart:math' as math;
import 'dart:ui';

import 'package:latlong2/latlong.dart';

import 'trechos_percurso.dart';

/// A distância na projeção Mercator mantém o ponto junto à linha do Mapbox.
class PercursoReproduzivel {
  PercursoReproduzivel(List<LatLng> pontos)
    : _pontos = List.unmodifiable(pontos) {
    for (final ponto in _pontos) {
      final anterior = _projecao.lastOrNull;
      final lng = ponto.longitude * math.pi / 180;
      final x = anterior == null
          ? lng
          : anterior.dx +
                (lng - anterior.dx + math.pi) % (2 * math.pi) -
                math.pi;
      final lat = ponto.latitude.clamp(-85.051129, 85.051129) * math.pi / 180;
      final posicao = Offset(x, math.log(math.tan(math.pi / 4 + lat / 2)));
      _distancias.add(
        anterior == null
            ? 0
            : _distancias.last +
                  (ponto is InicioTrecho ? 0 : (posicao - anterior).distance),
      );
      _projecao.add(posicao);
    }
  }

  static const duracaoMs = 5250;
  static const pulsoMs = 750;

  final List<LatLng> _pontos;
  final _projecao = <Offset>[];
  final _distancias = <double>[];

  bool get disponivel => (_distancias.lastOrNull ?? 0) > 0;
  LatLng get largada => _pontos.first;
  LatLng get chegada => _pontos.last;

  LatLng posicaoEm(double progresso) {
    if (progresso <= 0 || !disponivel) return largada;
    if (progresso >= 1) return chegada;
    final alvo = _distancias.last * progresso;
    var inicio = 1;
    var fim = _distancias.length - 1;
    while (inicio < fim) {
      final meio = (inicio + fim) ~/ 2;
      if (_distancias[meio] < alvo) {
        inicio = meio + 1;
      } else {
        fim = meio;
      }
    }
    final anterior = _distancias[inicio - 1];
    final fracao = (alvo - anterior) / (_distancias[inicio] - anterior);
    final ponto = Offset.lerp(
      _projecao[inicio - 1],
      _projecao[inicio],
      fracao,
    )!;
    final latitude =
        (2 * math.atan(math.exp(ponto.dy)) - math.pi / 2) * 180 / math.pi;
    final longitude = (ponto.dx * 180 / math.pi + 180) % 360 - 180;
    return LatLng(latitude, longitude);
  }
}
