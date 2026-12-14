import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';

/// Conservative spatial deadband. Never changes the stopwatch or declares fraud.
class FiltroQualidadeGps {
  const FiltroQualidadeGps();
  bool utilizavel(Position p) =>
      p.latitude.isFinite &&
      p.longitude.isFinite &&
      p.latitude >= -90 &&
      p.latitude <= 90 &&
      p.longitude >= -180 &&
      p.longitude <= 180 &&
      p.accuracy.isFinite &&
      p.accuracy > 0 &&
      p.accuracy <= 20;

  bool deslocamento(
    Position anterior,
    Position atual, {
    bool paradoConfirmado = false,
  }) {
    if (!utilizavel(atual) || !atual.timestamp.isAfter(anterior.timestamp)) {
      return false;
    }
    final metros = Geolocator.distanceBetween(
      anterior.latitude,
      anterior.longitude,
      atual.latitude,
      atual.longitude,
    );
    final velocidadeValida =
        atual.hasSpeed && atual.speed.isFinite && atual.speed >= 0;
    final incerteza = math.max(anterior.accuracy, atual.accuracy);
    final tolerancia = (incerteza * .5).clamp(3.0, 8.0);
    if (metros < tolerancia) return false;
    // Strong native STILL evidence expires in the caller, and speed can override it.
    if (paradoConfirmado && (!velocidadeValida || atual.speed < .8)) {
      return false;
    }
    if (velocidadeValida &&
        atual.speed < .15 &&
        atual.hasSpeedAccuracy &&
        atual.speedAccuracy.isFinite &&
        atual.speedAccuracy > 0 &&
        atual.speedAccuracy <= .75) {
      return false;
    }
    if (velocidadeValida &&
        atual.speed < .5 &&
        metros < (incerteza * 1.25).clamp(10.0, 25.0)) {
      return false;
    }
    return true;
  }
}
