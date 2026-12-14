import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:strider/modelos/filtro_qualidade_gps.dart';

Position gps(
  double metros, {
  int seconds = 0,
  double accuracy = 5,
  double speed = 2,
  bool speedAvailable = true,
  double speedAccuracy = 1,
}) => Position(
  latitude: -22.9 + metros / 111195,
  longitude: -43.2,
  timestamp: DateTime.utc(2026, 11, 29).add(Duration(seconds: seconds)),
  accuracy: accuracy,
  altitude: 10,
  altitudeAccuracy: 1,
  heading: 0,
  headingAccuracy: 1,
  speed: speed,
  speedAccuracy: speedAccuracy,
  hasSpeed: speedAvailable,
  hasSpeedAccuracy: speedAccuracy > 0,
);
void main() {
  const filtro = FiltroQualidadeGps();
  test('limite horizontal de 20m é inclusivo e rejeita leituras inválidas', () {
    expect(filtro.utilizavel(gps(0, accuracy: 20)), isTrue);
    for (final a in [20.001, 30.0, 0.0, -1.0, double.nan]) {
      expect(filtro.utilizavel(gps(0, accuracy: a)), isFalse);
    }
  });
  test('ruído dentro da incerteza não soma metros nem move a âncora', () {
    var anchor = gps(0, accuracy: 20);
    double metros = 0;
    for (final candidate in [
      gps(6, seconds: 3, accuracy: 20),
      gps(-5, seconds: 5, accuracy: 20),
      gps(12, seconds: 8, accuracy: 20),
    ]) {
      if (filtro.deslocamento(anchor, candidate)) {
        metros += Geolocator.distanceBetween(
          anchor.latitude,
          anchor.longitude,
          candidate.latitude,
          candidate.longitude,
        );
        anchor = candidate;
      }
    }
    expect(metros, closeTo(12, .2));
    expect(anchor.timestamp, gps(12, seconds: 8).timestamp);
  });
  test(
    'caminhada e corrida legítimas são mantidas com e sem velocidade nativa',
    () {
      expect(
        filtro.deslocamento(gps(0), gps(5, seconds: 4, speed: 1.25)),
        isTrue,
      );
      expect(
        filtro.deslocamento(gps(0), gps(15, seconds: 5, speed: 3)),
        isTrue,
      );
      expect(
        filtro.deslocamento(
          gps(0),
          gps(6, seconds: 5, speed: 0, speedAvailable: false),
        ),
        isTrue,
      );
    },
  );
  test('repouso confirmado e precisão de velocidade não viram zigue-zague', () {
    expect(
      filtro.deslocamento(
        gps(0),
        gps(12, seconds: 6, speed: 0, speedAccuracy: .2),
        paradoConfirmado: true,
      ),
      isFalse,
    );
    expect(
      filtro.deslocamento(
        gps(0),
        gps(18, seconds: 10, speed: 0, speedAccuracy: .2),
      ),
      isFalse,
    );
    expect(
      filtro.deslocamento(
        gps(0),
        gps(12, seconds: 4, speed: 3),
        paradoConfirmado: true,
      ),
      isTrue,
    );
  });
  test('timestamps repetidos ou anteriores não alteram percurso', () {
    expect(
      filtro.deslocamento(gps(0, seconds: 4), gps(20, seconds: 4)),
      isFalse,
    );
    expect(
      filtro.deslocamento(gps(0, seconds: 4), gps(20, seconds: 3)),
      isFalse,
    );
  });
}
