import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/modelos/progressao_corrida.dart';
import 'package:strider/telas/tela_estante_trofeus.dart';
import 'package:strider/ui/atalho_estante_trofeus.dart';
import 'package:strider/ui/resumo_home.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  ResumoHome home({
    ProgressaoCorrida progressao = const ProgressaoCorrida(kmCarreira: 150),
    VoidCallback? editar,
    VoidCallback? loja,
    VoidCallback? conquistas,
    VoidCallback? clas,
  }) => ResumoHome(
    nome: 'Corredor Strider',
    avatar: '🏃',
    moldura: 'Neon',
    progressao: progressao,
    kmSemana: 12.5,
    corridasSemana: 3,
    paceSemana: '5:20 /km',
    tempoSemana: '1h 6min',
    onEditar: editar ?? () {},
    onLoja: loja ?? () {},
    onConquistas: conquistas ?? () {},
    onClas: clas ?? () {},
    resumoConquistas: '8 troféus • 3 molduras desbloqueadas',
    estante: (builder) => AtalhoEstanteTrofeus(user: null, builder: builder),
  );

  testWidgets('Início mantém a patente e abre os quatro atalhos da grade', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(390, 850));
    addTearDown(() => t.binding.setSurfaceSize(null));
    var edits = 0, shops = 0, achievements = 0, clans = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              home(
                editar: () => edits++,
                loja: () => shops++,
                conquistas: () => achievements++,
                clas: () => clans++,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Corredor'), findsOneWidget);
    expect(t.widget<ProgressoRelevo>(find.byType(ProgressoRelevo)).value, .5);
    expect(find.text('12.5'), findsOneWidget);
    expect(find.text('5:20 /km'), findsOneWidget);
    expect(find.text('Planos / Upgrade'), findsNothing);
    expect(find.text('VOCÊ NÃO CORRE SOZINHO.'), findsNothing);
    expect(find.text('km da jornada'), findsNothing);
    await t.tap(find.byTooltip('Editar perfil'));
    await t.tap(find.text('Loja Strider'));
    final loja = t.getCenter(find.text('Loja Strider'));
    final estante = t.getCenter(find.text('Estante de Troféus'));
    final conquistas = t.getCenter(find.text('Suas Conquistas'));
    final clas = t.getCenter(find.text('Clãs'));
    expect(loja.dx, closeTo(conquistas.dx, .1));
    expect(estante.dx, closeTo(clas.dx, .1));
    expect(loja.dy, lessThan(conquistas.dy));
    await t.ensureVisible(find.text('Suas Conquistas'));
    await t.pumpAndSettle();
    await t.tap(find.text('Suas Conquistas'));
    await t.tap(find.text('Clãs'));
    expect([edits, shops, achievements, clans], [1, 1, 1, 1]);
    await t.ensureVisible(find.text('Estante de Troféus'));
    await t.pumpAndSettle();
    await t.tap(find.text('Estante de Troféus'));
    await t.pumpAndSettle();
    expect(find.byType(TelaEstanteTrofeus), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'prestígio usa a jornada atual e patente máxima mantém progresso completo',
    (t) async {
      for (final progressao in [
        const ProgressaoCorrida(kmCarreira: 1150, kmBase: 1000, prestigio: 1),
        const ProgressaoCorrida(kmCarreira: 1000),
      ]) {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListView(children: [home(progressao: progressao)]),
            ),
          ),
        );
        final indicator = t.widget<ProgressoRelevo>(
          find.byType(ProgressoRelevo),
        );
        expect(indicator.value, progressao.kmJornada >= 1000 ? 1 : .5);
        expect(find.text(progressao.patente), findsOneWidget);
        expect(t.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'Home cabe em 320px com fonte ampliada nos temas claro e escuro',
    (t) async {
      t.view.physicalSize = const Size(320, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      for (final theme in [StriderUI.theme, ThemeData.light()]) {
        await t.pumpWidget(
          MaterialApp(
            theme: theme,
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(22),
                  children: [home()],
                ),
              ),
            ),
          ),
        );
        await t.pump();
        await t.scrollUntilVisible(find.text('Clãs'), 150);
        await t.pump();
        expect(t.takeException(), isNull);
      }
    },
  );
}
