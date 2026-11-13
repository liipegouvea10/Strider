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
      'relation': 'incoming',
    },
    {
      'id': 'b',
      'name': 'Bia',
      'avatar': '⚡',
      'frame': 'Cyber',
      'relation': 'outgoing',
    },
    {
      'id': 'c',
      'name': 'Caio',
      'avatar': '🔥',
      'frame': 'Fogo',
      'relation': 'friends',
    },
  ];
  @override
  Future<String> regiao() async => '';
  @override
  Future<void> salvarRegiao(String value) async {}
  @override
  Future<void> amizade(String target, String action) async {
    actions.add('$target:$action');
    final p = people.firstWhere((p) => p['id'] == target);
    p['relation'] = action == 'accept'
        ? 'friends'
        : action == 'request'
        ? 'outgoing'
        : 'none';
  }

  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn == 'strider_people') {
      return {
        'items': people.where((p) => p['relation'] != 'none').toList(),
        'next_offset': null,
      };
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
          name: filter == 'friends' ? 'Minha amiga' : 'Corredora da comunidade',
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
      await tester.ensureVisible(find.text('2 Curtir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 Curtir'));
      await tester.pump();
      await tester.tap(find.text('2 Curtir'));
      await tester.pump();
      expect(calls, 1);
      done.complete({'liked': true, 'likes': 3});
      await tester.pumpAndSettle();
      expect(find.text('3 Curtido'), findsOneWidget);
    },
  );

  testWidgets('feed muda filtro e abre comentários com envio funcional', (
    tester,
  ) async {
    final service = FakeFeed();
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaFeed(service: service),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Corredora da comunidade'), findsOneWidget);
    await tester.tap(find.text('Amigos'));
    await tester.pumpAndSettle();
    expect(service.filter, 'friends');
    expect(find.text('Minha amiga'), findsOneWidget);
    await tester.ensureVisible(find.text('1 Comentários'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 Comentários'));
    await tester.pumpAndSettle();
    expect(find.text('Boa corrida!'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Vamos correr juntos!');
    await tester.tap(find.byTooltip('Enviar comentário'));
    await tester.pumpAndSettle();
    expect(service.body, 'Vamos correr juntos!');
    expect(find.text('Vamos correr juntos!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'rede separa convites recebidos, enviados e amigos e aceita convite',
    (tester) async {
      final service = FakeFeed();
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaAmigos(service: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('CONVITES RECEBIDOS'), findsOneWidget);
      await tester.ensureVisible(find.text('ACEITAR'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ACEITAR'));
      await tester.pumpAndSettle();
      expect(service.actions, ['a:accept']);
      expect(find.text('CONVITES RECEBIDOS'), findsNothing);
      await tester.scrollUntilVisible(find.text('AMIGOS'), 250);
      await tester.pumpAndSettle();
      expect(find.text('AMIGOS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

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
