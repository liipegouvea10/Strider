import 'package:latlong2/latlong.dart';

/// Primeiro ponto registrado depois de uma pausa ou perda de GPS.
class InicioTrecho extends LatLng {
  const InicioTrecho(super.latitude, super.longitude);
}

const chaveInicioTrecho = 'segment_start';

Set<int> iniciosDosTrechos(List<LatLng> pontos) => {
  for (var i = 1; i < pontos.length; i++)
    if (pontos[i] is InicioTrecho) i,
};

List<List<LatLng>> trechosPercurso(List<LatLng> pontos) {
  final trechos = <List<LatLng>>[];
  for (final ponto in pontos) {
    if (trechos.isEmpty || ponto is InicioTrecho) trechos.add([]);
    trechos.last.add(ponto);
  }
  return trechos;
}
