import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/modelos/progressao_corrida.dart';
import 'package:strider/ui/painel_patente.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/ui/estrelas_prestigio.dart';
import 'package:strider/servico_armazenamento.dart';

void main() {
  test('patentes respeitam todos os limites sem depender de XP', () {
    for (final e in <double, String>{
      0: 'Aspirante',
      99.999: 'Aspirante',
      100: 'Corredor',
      199.999: 'Corredor',
      200: 'PRO',
      499.999: 'PRO',
      500: 'Elite',
      999.999: 'Elite',
      1000: 'Lenda / Strider',
      1400: 'Lenda / Strider',
    }.entries) {
      final p = ProgressaoCorrida(kmCarreira: e.key);
      expect(p.patente, e.value);
      expect(p.progresso, inInclusiveRange(0, 1));
      expect(p.podePrestigiar, e.key >= 1000);
    }
  });
  test('prestígio reinicia só a jornada e termina no quinto', () {
    final p = ProgressaoCorrida.fromMap({
      'kmTotal': 1250,
      'prestigioBaseKm': 1250,
      'prestigio': 1,
    });
    expect(p.kmCarreira, 1250);
    expect(p.kmJornada, 0);
    expect(p.patente, 'Aspirante');
    expect(p.podePrestigiar, isFalse);
    expect(
      const ProgressaoCorrida(
        kmCarreira: 2250,
        kmBase: 1250,
        prestigio: 1,
      ).podePrestigiar,
      isTrue,
    );
    expect(
      const ProgressaoCorrida(
        kmCarreira: 6000,
        kmBase: 5000,
        prestigio: 5,
      ).podePrestigiar,
      isFalse,
    );
    expect(ServicoArmazenamento.precosMolduras.containsKey('Imortal'), isFalse);
  });
  testWidgets(
    'ativação só aparece a 1000 km e passa a ação ao confirmar na tela',
    (tester) async {
      var clicks = 0;
      for (final km in [999.0, 1000.0]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: PainelPatente(
                  progressao: ProgressaoCorrida(kmCarreira: km),
                  corridas: 10,
                  onPrestigio: () => clicks++,
                ),
              ),
            ),
          ),
        );
        expect(
          find.text('Ativar Prestígio'),
          km == 1000 ? findsOneWidget : findsNothing,
        );
        if (km == 1000) await tester.tap(find.text('Ativar Prestígio'));
        expect(tester.takeException(), isNull);
      }
      expect(clicks, 1);
    },
  );
  testWidgets(
    'cinco estrelas de Rubi respeitam movimento reduzido e avatar compacto',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 60,
                  height: 48,
                  child: StriderAvatar(
                    avatar: '🏃',
                    radius: 18,
                    prestigio: 5,
                    frameId: 'Imortal',
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(5));
      expect(find.byType(EstrelasPrestigio), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('brilho Rubi anima sem alterar a contagem das estrelas', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: EstrelasPrestigio(prestigio: 5))),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(5));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
