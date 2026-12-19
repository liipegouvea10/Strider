import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/ui/acoes_perfil_corredor.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/social/grupos_perfil.dart';
import 'package:strider/telas/telas_social.dart';
import 'package:strider/telas/historico_duelos.dart';
import 'package:strider/telas/tela_amigos.dart';
import 'package:strider/telas/tela_estante_trofeus.dart';
import 'package:strider/ui/atalho_perfil_quadrado.dart';
import 'feed_amigos_test.dart' show FakeFeed;
import 'clans_publicos_clock_test.dart' show GrupoFake;

class PerfilFake extends FakeFeed {
  String? historyUser;
  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn == 'strider_duel_history') {
      historyUser = params['p_user'];
      return {'items': [], 'total': 0};
    }
    if (fn == 'strider_public_trophies') {
      return {
        'items': [
          {
            'id': 'd1',
            'title': 'Primeiros 5K',
            'description': 'Complete uma corrida de 5 km.',
            'category': 'Distância',
            'rarity': 'comum',
            'unlocked': true,
            'unlocked_at': '2026-11-15T12:00:00Z',
          },
          {
            'id': 'v5',
            'title': 'Ritmo veloz',
            'description': 'Supere a marca de ritmo.',
            'category': 'Velocidade',
            'rarity': 'epico',
            'unlocked': false,
          },
        ],
      };
    }
    return super.pagina(fn, params);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final family in ['BarlowCondensed', 'PlusJakartaSans']) {
      final fonts = FontLoader(family);
      for (final weight in [
        'Regular',
        'Medium',
        'SemiBold',
        'Bold',
        'ExtraBold',
      ]) {
        fonts.addFont(
          rootBundle.load('assets/fonts/sport/$family-$weight.ttf'),
        );
      }
      await fonts.load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'public actions stay side by side with 12px gap at 320px and text scale $scale',
      (t) async {
        await t.binding.setSurfaceSize(const Size(320, 1000));
        addTearDown(() => t.binding.setSurfaceSize(null));
        await t.pumpWidget(
          MaterialApp(
            theme: StriderUI.theme,
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(20),
                  child: AcoesPerfilCorredor(
                    following: false,
                    onSeguir: () {},
                    onDesafiar: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final follow = t.getRect(
              find.byKey(const ValueKey('acao-seguir-perfil')),
            ),
            duel = t.getRect(
              find.byKey(const ValueKey('acao-desafiar-perfil')),
            );
        expect(duel.left - follow.right, closeTo(12, .01));
        expect(follow.top, closeTo(duel.top, .01));
        expect(follow.height, closeTo(duel.height, .01));
        expect(follow.height, greaterThanOrEqualTo(48));
        expect(find.text('+ Seguir'), findsOneWidget);
        expect(find.text('Desafiar para Duelo'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets('Atividades e Clã animam a seleção antes de abrir', (t) async {
    final grupos = GrupoFake();
    addTearDown(grupos.events.close);
    t.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    addTearDown(
      t.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );

    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                AbasPerfil3D(
                  selecionada: 'Progresso',
                  visualPerfil: true,
                  onSelecionar: (_) {},
                  onAbrirAtividades: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) =>
                          const Scaffold(body: Text('Histórico de atividades')),
                    ),
                  ),
                ),
                GruposPerfil(
                  user: 'me',
                  service: grupos,
                  compacto: true,
                  visualPerfil: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();

    Finder botao(String titulo) => find.ancestor(
      of: find.text(titulo),
      matching: find.byType(BotaoRelevo),
    );

    Color? fundo(Finder alvo) {
      final superficie = find
          .descendant(of: alvo, matching: find.byType(Container))
          .first;
      return (t.widget<Container>(superficie).decoration as BoxDecoration)
          .color;
    }

    final progresso = botao('Progresso');
    final destinos = [
      ('Atividades', find.text('Histórico de atividades')),
      ('Clã', find.byType(TelaClan)),
    ];
    for (final (titulo, destino) in destinos) {
      final alvo = botao(titulo);
      expect(t.widget<BotaoRelevo>(alvo).ativo, isFalse);
      final inicial = fundo(alvo);
      await t.tap(find.text(titulo));
      await t.pump();
      await t.pump(const Duration(milliseconds: 80));

      expect(destino, findsNothing);
      expect(t.widget<BotaoRelevo>(alvo).ativo, isTrue);
      expect(fundo(alvo), isNot(inicial));
      expect(fundo(alvo), isNot(StriderUI.selectedSurface));
      if (titulo == 'Atividades') {
        expect(t.widget<BotaoRelevo>(progresso).ativo, isFalse);
      }

      await t.pumpAndSettle();
      expect(destino, findsOneWidget);
      Navigator.of(t.element(destino)).pop();
      await t.pumpAndSettle();
      expect(t.widget<BotaoRelevo>(alvo).ativo, isFalse);
      expect(t.widget<BotaoRelevo>(progresso).ativo, isTrue);
    }
  });

  testWidgets(
    'public profile preserves content, follow state and duel invitation flow',
    (t) async {
      await t.binding.setSurfaceSize(const Size(400, 1000));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final s = PerfilFake(), key = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: StriderUI.theme,
            home: PerfilCorredor(id: 'a', service: s),
          ),
        ),
      );
      await t.pumpAndSettle();
      for (final text in [
        'Ana',
        'Seguidores',
        'Seguindo',
        'Progresso',
        'Atividades',
        'Troféus',
        'SUA PATENTE',
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      await t.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        final file = File('build/qa/perfil-acoes.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(data!.buffer.asUint8List());
      });
      await t.tap(find.text('+ Seguir'));
      await t.pumpAndSettle();
      expect(s.actions, ['a:true']);
      expect(find.text('✓ Seguindo'), findsOneWidget);
      await t.tap(find.text('✓ Seguindo'));
      await t.pumpAndSettle();
      expect(s.actions, ['a:true']);
      await t.tap(find.widgetWithText(TextButton, 'Deixar de seguir'));
      await t.pumpAndSettle();
      expect(s.actions, ['a:true', 'a:false']);
      await t.tap(find.text('Desafiar para Duelo'));
      await t.pumpAndSettle();
      expect(find.text('Desafiar Ana'), findsOneWidget);
      expect(find.text('ENVIAR CONVITE'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'public profile aligns the three shortcuts and opens that runner history',
    (t) async {
      final s = PerfilFake();
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: PerfilCorredor(id: 'a', service: s),
        ),
      );
      await t.pumpAndSettle();
      final button = find.byType(AcessoHistoricoDuelos);
      final title = find.text('Histórico de Duelos');
      final tiles = [
        for (final label in [
          'Estante de troféus',
          'Clã',
          'Histórico de Duelos',
        ])
          t.getRect(
            find.ancestor(
              of: find.text(label),
              matching: find.byType(AtalhoPerfilQuadrado),
            ),
          ),
      ];
      for (var index = 1; index < tiles.length; index++) {
        expect(tiles[index].left - tiles[index - 1].right, closeTo(8, .1));
        expect(tiles[index].top, closeTo(tiles.first.top, .1));
        expect(tiles[index].width, closeTo(tiles.first.width, .1));
        expect(tiles[index].height, closeTo(tiles.first.height, .1));
      }
      expect(t.getCenter(title).dx, closeTo(t.getCenter(button).dx, .1));
      await t.tap(title);
      await t.pumpAndSettle();
      expect(find.byType(HistoricoDuelos), findsOneWidget);
      expect(s.historyUser, 'a');
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'public trophy shelf filters the catalog and shows goal and date',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: PerfilCorredor(id: 'a', service: PerfilFake()),
        ),
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Estante de troféus'));
      await t.tap(find.text('Estante de troféus'));
      await t.pumpAndSettle();
      expect(find.byType(TelaEstanteTrofeus), findsOneWidget);
      expect(find.text('1 de 2 conquistados'), findsOneWidget);
      expect(
        t.getTopLeft(find.text('Comuns')).dy,
        lessThan(t.getTopLeft(find.text('Épicos')).dy),
      );
      await t.tap(find.text('Primeiros 5K'));
      await t.pumpAndSettle();
      expect(find.text('Desbloqueado'), findsOneWidget);
      expect(find.text('15/11/2026'), findsOneWidget);
      expect(find.text('Complete uma corrida de 5 km.'), findsOneWidget);
      await t.tap(find.byTooltip('Fechar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Todas as categorias'));
      await t.pumpAndSettle();
      await t.tap(find.text('Ritmo').last);
      await t.pumpAndSettle();
      expect(find.text('Primeiros 5K'), findsNothing);
      await t.tap(find.text('Ritmo veloz'));
      await t.pumpAndSettle();
      expect(find.text('Bloqueado'), findsOneWidget);
      expect(find.text('Como desbloquear'), findsOneWidget);
      expect(find.text('Supere a marca de ritmo.'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
