import 'package:flutter/material.dart';
import 'package:strider/telas/tela_conquistas.dart';
import 'package:strider/servico_armazenamento.dart';
import 'package:strider/ui/celebracao_trofeus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strider/conquistas_recentes.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const antiga = {'id': 'old', 'title': 'Antiga', 'unlocked': true};
  const nova = {'id': 'new', 'title': 'Nova', 'unlocked': true};
  test(
    'baseline não comemora histórico e desbloqueio confirmado é persistido uma vez',
    () async {
      final registro = ConquistasRecentes('conta-a');
      await registro.registrar([antiga]);
      expect(registro.pendentes, isEmpty);
      await Future.wait([
        registro.registrar([antiga, nova]),
        registro.registrar([antiga, nova]),
      ]);
      expect(registro.pendentes.map((e) => e['id']), ['new']);
      final reaberto = ConquistasRecentes('conta-a');
      await reaberto.carregar();
      expect(reaberto.idsRecentes, {'new'});
      expect(reaberto.pendentes.length, 1);
      await reaberto.confirmar({'new'});
      final novamente = ConquistasRecentes('conta-a');
      await novamente.carregar();
      await novamente.registrar([antiga, nova]);
      expect(novamente.pendentes, isEmpty);
      expect(novamente.idsRecentes, {'new'});
    },
  );
  test(
    'respostas parciais não removem conhecidos e contas ficam isoladas',
    () async {
      final a = ConquistasRecentes('a'), b = ConquistasRecentes('b');
      await a.registrar([antiga]);
      await a.registrar([]);
      await a.registrar([antiga]);
      expect(a.pendentes, isEmpty);
      await b.registrar([antiga, nova]);
      expect(b.pendentes, isEmpty);
      await a.registrar([antiga, nova]);
      expect(a.pendentes.length, 1);
      expect(b.recentes, isEmpty);
    },
  );
  test(
    'baseline de molduras evita comemorar histórico e persiste novos marcos',
    () async {
      final r = ConquistasRecentes('frame-baseline');
      const old = {'id': 'frame-5km', 'unlocked': true};
      const next = {'id': 'frame-10km', 'unlocked': true};
      await r.registrar([old], silencioso: true);
      expect(r.pendentes, isEmpty);
      await r.registrar([old, next]);
      expect(r.pendentes.map((t) => t['id']), ['frame-10km']);
      await r.registrar([next]);
      expect(r.pendentes, hasLength(1));
      await r.confirmar({'frame-10km'});
      expect(r.pendentes, isEmpty);
    },
  );
  testWidgets('novas conquistas aparecem no perfil e na galeria com destaque', (
    t,
  ) async {
    final registro = ConquistasRecentes.para(ServicoArmazenamento.contaAtual);
    await registro.registrar([]);
    const item = {
      'id': 'badge-test',
      'title': 'Nova medalha confirmada',
      'unlocked': true,
      'description': 'Meta atingida',
      'category': 'Corridas',
      'rarity': 'comum',
    };
    await registro.registrar([item]);
    var opened = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PainelConquistasRecentes(
            registro: registro,
            onAbrir: () => opened++,
          ),
        ),
      ),
    );
    expect(find.text('NOVO'), findsOneWidget);
    await t.tap(find.text('Nova medalha confirmada'));
    expect(opened, 1);
    await t.pumpWidget(
      const MaterialApp(home: TelaConquistas(localItems: [item])),
    );
    await t.pumpAndSettle();
    expect(find.text('NOVO · DESBLOQUEADO'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
