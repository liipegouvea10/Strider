import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/modelos/progressao_corrida.dart';
import 'package:strider/telas/hierarquia_patentes.dart';
import 'package:strider/ui/celebracao_progressao.dart';
import 'package:strider/ui/emblema_progressao.dart';
import 'package:strider/ui/painel_patente.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/ui/estrelas_prestigio.dart';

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

  testWidgets('perfil abre galeria 3D com o histórico e o nível atual', (
    t,
  ) async {
    const progressao = ProgressaoCorrida(
      kmCarreira: 3750,
      kmBase: 3000,
      prestigio: 3,
    );
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Scaffold(
          body: ListView(
            children: [
              const Center(
                child: StriderAvatar(
                  avatar: 'A',
                  radius: 44,
                  prestigio: 3,
                  seloPrestigio3D: true,
                ),
              ),
              PainelPatente(
                progressao: progressao,
                corridas: 12,
                onPrestigio: () {},
              ),
            ],
          ),
        ),
      ),
    );
    final selo = find.byType(SeloPrestigio3D);
    expect(selo, findsOneWidget);
    final foto = t.getRect(find.byType(StriderAvatar));
    final emblema = t.getRect(selo);
    expect(emblema.width, lessThan(foto.width / 3));
    expect(emblema.center.dx, greaterThan(foto.center.dx));
    expect(emblema.center.dy, greaterThan(foto.center.dy));
    final acesso = find.text('Galeria de Patentes e Prestígios');
    await t.ensureVisible(acesso);
    await t.tap(acesso);
    await t.pumpAndSettle();
    expect(find.byType(HierarquiaPatentes), findsOneWidget);
    expect(find.text('Patente Atual'), findsOneWidget);
    final artes = t.widgetList<EmblemaProgressao>(
      find.byType(EmblemaProgressao),
    );
    expect(artes.singleWhere((a) => a.arquivo == 'lenda').bloqueado, isFalse);
    await t.scrollUntilVisible(find.text('Rubi'), 180);
    final estrelas = t.widgetList<EmblemaProgressao>(
      find.byType(EmblemaProgressao),
    );
    expect(
      estrelas.singleWhere((a) => a.arquivo == 'prestigio_5').bloqueado,
      isTrue,
    );
    expect(
      estrelas.singleWhere((a) => a.arquivo == 'prestigio_3').bloqueado,
      isFalse,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('celebração de patente usa o escudo e pode ser fechada', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => celebrarProgressao(
                context,
                progresso: const ProgressaoCorrida(kmCarreira: 102),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(find.text('NOVA PATENTE'), findsOneWidget);
    expect(find.text('CORREDOR'), findsOneWidget);
    expect(
      t.widget<EmblemaProgressao>(find.byType(EmblemaProgressao)).arquivo,
      'corredor',
    );
    await t.tap(find.text('Continuar'));
    await t.pumpAndSettle();
    expect(find.text('NOVA PATENTE'), findsNothing);
  });
}
