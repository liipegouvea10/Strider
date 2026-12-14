import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/telas/tela_store.dart';

void main() {
  testWidgets('loja apresenta planos, pacote único e conquistas', (t) async {
    await t.pumpWidget(const MaterialApp(home: TelaStore()));
    for (final label in [
      'Planos',
      'PRO 1 • PRO 2',
      'Pacote de Molduras',
      'Molduras de Conquista',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });
}
