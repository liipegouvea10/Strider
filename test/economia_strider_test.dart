import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/moldura_premium.dart';
import 'package:strider/servico_competicao.dart';

void main() {
  test('catálogo separa distância de carreira de compras e planos', () {
    final metas = EstiloMoldura.catalogo.where((m) => m.km != null);
    expect(metas.map((m) => m.km), [5, 10, 50, 100, 200, 500, 1000]);
    for (final m in metas) {
      expect(m.liberada(m.km! - .01, true), false);
      expect(m.liberada(m.km!, false), true);
    }
    final pack = EstiloMoldura.catalogo.where((m) => m.exclusiva);
    expect(pack, hasLength(6));
    for (final m in pack) {
      expect(m.liberada(10000, false), false);
      expect(m.liberada(0, true), true);
    }
    expect(EstiloMoldura.obter('antiga').nome, 'Sem moldura');
    expect(
      [
        for (final id in ['pro1', 'pro2', 'pro3']) PlanoStrider(id: id).nome,
      ],
      ['Pro 1', 'Pro 2', 'Pro 3'],
    );
  });
}
