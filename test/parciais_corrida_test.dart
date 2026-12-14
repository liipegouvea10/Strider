import 'package:flutter_test/flutter_test.dart';
import 'package:strider/modelos/parciais_corrida.dart';

void main() {
  test(
    'interpola um segmento entre dois km e a fração final, preservando o tempo',
    () {
      final r = ParciaisCorrida()
        ..referencia(100)
        ..registrar(2300, 690000, 123);
      final data = r.resumo(693000);
      final splits = data['splits'] as List;
      expect(splits.map((s) => s['m']), [1000, 1000, 300]);
      expect(splits.map((s) => s['s']), [300, 300, 93]);
      expect(splits.last['e'], closeTo(3, .01));
    },
  );
  test('retoma com nova altitude de referência e não inventa elevação', () {
    final r = ParciaisCorrida()
      ..referencia(null)
      ..registrar(500, 150000, null)
      ..referencia(1000)
      ..registrar(500, 300000, 1010);
    expect(r.resumo(300000)['splits'].single['e'], isNull);
  });
}
