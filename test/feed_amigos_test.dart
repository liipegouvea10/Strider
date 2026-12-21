import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:strider/servico_social.dart';
import 'package:strider/servico_feed.dart';
import 'package:strider/telas/tela_amigos.dart';
import 'package:strider/telas/tela_feed.dart';
import 'package:strider/ui/card_corrida.dart';
import 'package:strider/ui/mapa_publicacao_feed.dart';
import 'package:strider/ui/strider_ui.dart';

Map<String, dynamic> post({String name = 'Corredora da comunidade'}) => {
  'id': 'post-1',
  'user_id': 'person-1',
  'name': name,
  'avatar': '🏃‍♀️',
  'frame': 'Neon',
  'caption': 'Mais uma manhã de movimento. Cada passo conta!',
  'photo_path': null,
  'created_at': DateTime.now()
      .subtract(const Duration(minutes: 12))
      .toIso8601String(),
  'visibility': 'public',
  'region': 'Rio de Janeiro / RJ',
  'km': 5.25,
  'seconds': 1575,
  'likes': 2,
  'liked': false,
  'comments': 1,
  'route': [
    {'x': .1, 'y': .8},
    {'x': .25, 'y': .4},
    {'x': .5, 'y': .55},
    {'x': .8, 'y': .1},
    {'x': .9, 'y': .6},
  ],
};

class FakeFeed implements ServicoFeed {
  final actions = <String>[];
  String filter = '';
  String? body;
  final people = <Map<String, dynamic>>[
    {
      'id': 'a',
      'name': 'Ana',
      'avatar': '🏃',
      'frame': 'Ouro',
      'following': false,
    },
    {
      'id': 'b',
      'name': 'Bia',
      'avatar': '⚡',
      'frame': 'Cyber',
      'following': false,
    },
    {
      'id': 'c',
      'name': 'Caio',
      'avatar': '🔥',
      'frame': 'Fogo',
      'following': true,
    },
  ];
  @override
  Future<String> regiao() async => '';
  @override
  Future<void> salvarRegiao(String value) async {}
  @override
  Future<void> seguir(String target, bool ativo) async {
    actions.add('$target:$ativo');
    people.firstWhere((p) => p['id'] == target)['following'] = ativo;
  }

  @override
  String get owner => 'me';
  @override
  Stream<void> observarRede() => const Stream.empty();
  @override
  Stream<void> observarGrupos() => const Stream.empty();
  @override
  Future<List<Map<String, dynamic>>> convitesRecebidos() async => [];

  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if ([
      'strider_managed_clans',
      'strider_profile_clans',
      'strider_clan_invite_state',
    ].contains(fn)) {
      return {'items': [], 'members': []};
    }
    if (fn == 'strider_social_profile') {
      final p = people.firstWhere((p) => p['id'] == params['p_id']);
      return {
        ...p,
        'followers': p['following'] == true ? 1 : 0,
        'following_count': 2,
      };
    }
    if (fn == 'strider_public_profile_details') {
      return {
        'km_total': 125,
        'runs': 10,
        'seconds': 36000,
        'prestige': 0,
        'prestige_base_km': 0,
        'trophies': [
          {
            'id': 't1',
            'title': 'Conquista pública',
            'description': 'Meta pública',
            'unlocked': true,
            'unlocked_at': '2026-11-01T12:00:00Z',
          },
        ],
      };
    }
    if (fn == 'strider_public_trophies') {
      return {
        'items': [
          {
            'id': 't1',
            'title': 'Conquista pública',
            'description': 'Meta pública',
            'unlocked': true,
            'category': 'Corridas',
            'rarity': 'comum',
          },
        ],
      };
    }
    if (fn == 'strider_public_runs') {
      return {
        'items': [post()],
        'count': 1,
        'km': 5.25,
        'seconds': 1575,
      };
    }
    if (fn == 'strider_public_gallery') return {'items': [], 'count': 0};
    if (fn == 'strider_network') {
      return {'items': people, 'next_offset': null};
    }
    if (fn == 'strider_comments') {
      return {
        'items': [
          {
            'id': 'comment-1',
            'name': 'Ana',
            'avatar': '🏃',
            'frame': 'Ouro',
            'body': body ?? 'Boa corrida!',
          },
        ],
        'next_cursor': null,
      };
    }
    filter = params['p_filter'] as String;
    return {
      'items': [
        post(
          name: filter == 'following'
              ? 'Minha amiga'
              : 'Corredora da comunidade',
        ),
      ],
      'next_cursor': null,
    };
  }

  @override
  Future<Map<String, dynamic>> curtir(String id, bool liked) async => {
    'liked': liked,
    'likes': liked ? 3 : 2,
  };
  @override
  Future<void> comentar(String post, String id, String text) async {
    body = text;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

void main() {
  test('foto do feed preserva proporção e remove metadados textuais', () {
    final source = img.Image(width: 40, height: 80)
      ..textData = {'Location': 'Fixture private data'};
    final original = img.encodePng(source);
    expect(
      img.decodePng(original)!.textData!['Location'],
      'Fixture private data',
    );
    final prepared = img.decodePng(
      prepararFoto({'bytes': original, 'circle': false}),
    )!;
    expect(prepared.height, prepared.width * 2);
    expect(prepared.textData ?? {}, isEmpty);
  });
  testWidgets(
    'card mostra métricas e bloqueia curtidas duplicadas enquanto envia',
    (tester) async {
      var calls = 0;
      final done = Completer<Map<String, dynamic>>();
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: CardCorrida(
                post: post(),
                onCurtir: (_) {
                  calls++;
                  return done.future;
                },
                onComentarios: () {},
              ),
            ),
          ),
        ),
      );
      expect(find.text('5.25'), findsOneWidget);
      expect(find.text('5:00'), findsOneWidget);
      expect(find.text('26min 15s'), findsOneWidget);
      await tester.ensureVisible(find.text('2 curtidas'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Curtir'));
      await tester.pump();
      await tester.tap(find.byTooltip('Curtir'));
      await tester.pump();
      expect(calls, 1);
      done.complete({'liked': true, 'likes': 3});
      await tester.pumpAndSettle();
      expect(find.text('3 curtidas'), findsOneWidget);
    },
  );

  testWidgets('mapa ocupa a largura do post sem foto e abre o percurso', (
    tester,
  ) async {
    final dados = post()
      ..['feed_map'] = [
        {'lat': -22.91, 'lng': -43.17},
        {'lat': -22.90, 'lng': -43.18},
      ];
    int? pagina;
    Future<void> mostrar() => tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Scaffold(
          body: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: CardCorrida(
                post: dados,
                resumoNoFeed: true,
                onAbrirAnexo: (i) => pagina = i,
                onCurtir: (_) async => {},
                onComentarios: () {},
              ),
            ),
          ),
        ),
      ),
    );

    await mostrar();
    final mapa = find.byType(MapaPublicacaoFeed);
    expect(mapa, findsOneWidget);
    expect(tester.getSize(mapa).width, greaterThan(330));
    await tester.tap(mapa);
    expect(pagina, -1);

    dados.remove('feed_map');
    await mostrar();
    expect(mapa, findsNothing);
    final tracado = find.byType(MiniRotaFeed);
    expect(tester.getSize(tracado).width, greaterThan(330));
    await tester.tap(tracado);
    expect(pagina, -1);

    dados.remove('route');
    await mostrar();
    expect(mapa, findsNothing);
    expect(tracado, findsNothing);
  });

  testWidgets('feed muda filtro e abre comentários com envio funcional', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = FakeFeed();
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaFeed(service: service),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Corredora da comunidade'), findsOneWidget);
    await tester.tap(find.text('Seguindo'));
    await tester.pumpAndSettle();
    expect(service.filter, 'following');
    expect(find.text('Minha amiga'), findsOneWidget);
    await tester.ensureVisible(find.text('1 Comentários'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 Comentários'));
    await tester.pumpAndSettle();
    expect(find.text('Boa corrida!'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Vamos correr juntos!');
    await tester.tap(find.byTooltip('Enviar comentário'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceitar e continuar'));
    await tester.pumpAndSettle();
    expect(service.body, 'Vamos correr juntos!');
    expect(find.text('Vamos correr juntos!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rede segue e deixa de seguir sem aceite', (tester) async {
    final service = FakeFeed();
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaAmigos(service: service),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seguir').first);
    await tester.pumpAndSettle();
    expect(service.actions, ['a:true']);
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Ana'),
        matching: find.text('Seguindo'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Deixar de seguir Ana?'), findsOneWidget);
    expect(service.actions, ['a:true']);
    await tester.tap(find.text('Continuar seguindo'));
    await tester.pumpAndSettle();
    expect(service.actions, ['a:true']);
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Ana'),
        matching: find.text('Seguindo'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Deixar de seguir'));
    await tester.pumpAndSettle();
    expect(service.actions, ['a:true', 'a:false']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('perfil público mantém abas e ações de leitura', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(412, 940);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    final service = FakeFeed();
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: PerfilCorredor(id: 'a', service: service),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('CORREDOR'), findsOneWidget);
    expect(find.text('Editar perfil'), findsNothing);
    expect(find.byType(Dismissible), findsNothing);
    await t.tap(find.text('Atividades'));
    await t.pumpAndSettle();
    expect(find.text('Atividades públicas'), findsOneWidget);
    expect(find.byType(Dismissible), findsNothing);
    await t.tap(find.text('Troféus'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Conquista pública'), 200);
    expect(find.text('Conquista pública'), findsOneWidget);
    expect(find.text('Excluir'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('perfil visitado atualiza contadores e abre a lista', (t) async {
    final service = FakeFeed();
    await t.pumpWidget(
      MaterialApp(
        home: PerfilCorredor(id: 'a', service: service),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Seguidores'), findsOneWidget);
    expect(find.text('0'), findsWidgets);
    await t.tap(find.text('+ Seguir'));
    await t.pumpAndSettle();
    expect(find.text('Seguidores'), findsOneWidget);
    expect(find.text('1'), findsWidgets);
    await t.tap(find.text('Seguidores'));
    await t.pumpAndSettle();
    expect(find.text('Buscar corredor'), findsOneWidget);
    expect(service.actions, ['a:true']);
  });

  testWidgets('card e rede cabem em tela estreita com texto ampliado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: CardCorrida(
                post: post(),
                onCurtir: (_) async => {'liked': true, 'likes': 3},
                onComentarios: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: TelaAmigos(service: FakeFeed()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  if (const bool.fromEnvironment('STRIDER_PREVIEW')) {
    testWidgets('exporta demonstração visual com dados fictícios', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(824, 1760);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fonts = FontLoader('Montserrat')
        ..addFont(rootBundle.load('assets/fonts/Montserrat-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Montserrat-Bold.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Montserrat-Black.ttf'));
      await fonts.load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: StriderUI.theme,
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 24),
                    const Text(
                      'FEED DE CORRIDAS',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 24,
                      ),
                    ),
                    const Text(
                      'Demonstração com dados fictícios',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                    const SizedBox(height: 24),
                    CardCorrida(
                      post: post()..['avatar'] = 'S',
                      onCurtir: (_) async => {'liked': true, 'likes': 3},
                      onComentarios: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        await File(
          const String.fromEnvironment('STRIDER_OUTPUT'),
        ).writeAsBytes(data!.buffer.asUint8List());
        img.dispose();
      });
    });
  }
}
