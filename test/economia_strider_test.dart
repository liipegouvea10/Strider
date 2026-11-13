import 'package:flutter_test/flutter_test.dart';
import 'package:strider/servico_armazenamento.dart';
import 'package:strider/servico_competicao.dart';
import 'package:strider/ui/moldura_premium.dart';
import 'package:strider/economia_strider.dart';

void main() {
  test('somente quilômetros completos rendem moedas, sem valor inválido', () {
    for (final entry in {
      0.0: 0,
      .999: 0,
      1.0: 50,
      1.99: 50,
      2.0: 100,
      42.195: 2100,
    }.entries) {
      expect(ServicoArmazenamento.moedasPorKm(entry.key), entry.value);
    }
    expect(ServicoArmazenamento.moedasPorKm(double.nan), 0);
    expect(ServicoArmazenamento.moedasPorKm(double.infinity), 0);
  });
  test(
    'exclusivas não são vendidas e todos os produtos têm visual próprio',
    () {
      const prices = ServicoArmazenamento.precosMolduras;
      expect(prices.length, greaterThanOrEqualTo(20));
      expect(prices.keys.any((id) => id.startsWith('PRO')), isFalse);
      for (final id in prices.keys) {
        expect(EstiloMoldura.obter(id).id, id);
        expect(prices[id], inInclusiveRange(500, 15000));
      }
      expect(PacoteMoedas.catalogo.map((p) => p.moedas), [
        150,
        500,
        2000,
        5000,
      ]);
    },
  );
  test('planos usam orçamento semanal e mantêm IDs anteriores', () {
    expect(const PlanoStrider(id: 'pro1').nome, 'PRO');
    expect(const PlanoStrider(id: 'pro2').nome, 'ELITE');
    expect(const PlanoStrider(id: 'pro3').nome, 'LEGEND');
    expect(const PlanoStrider(id: 'pro3').pro, isTrue);
    expect(const PlanoStrider(id: 'pro1').limiteBoost, 0);
    expect(const PlanoStrider(id: 'pro2').limiteBoost, 0);
    expect(const PlanoStrider(id: 'pro3').limiteBoost, 0);
  });
}
