import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/social/tela_criar_post.dart';
import 'package:strider/telas/tela_feed.dart';
import 'package:strider/telas/tela_amigos.dart';
import 'package:strider/ui/botao_seguir.dart';
import 'package:strider/ui/midias_atividade.dart';
import 'package:strider/ui/galeria_corrida.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/ui/card_corrida.dart';
import 'feed_amigos_test.dart' show FakeFeed, post;

class RedeSocialFake extends FakeFeed {
  final eventos = StreamController<void>.broadcast();
  final chamadas = <Map<String, dynamic>>[];
  final posts = <Map<String, dynamic>>[
    {
      ...post(),
      'post_type': 'social',
      'following': false,
      'caption': 'Uma história real, sem corrida vinculada.',
      'media': [],
    },
  ];
  bool bloqueado = false;
  @override
  void conferir() {}
  @override
  Future<void> seguir(String target, bool ativo) async {
    actions.add('$target:$ativo');
    for (final p in posts.where((p) => p['user_id'] == target)) {
      p['following'] = ativo;
    }
  }

  @override
  Future<bool> publicarComFila(String id, Map<String, dynamic> dados) async {
    await chamar('strider_publish_social', {
      'p_id': id,
      'p_caption': dados['caption'],
      'p_media': [],
    });
    return true;
  }

  @override
  Stream<void> observarFeed() => eventos.stream;
  @override
  Future<dynamic> chamar(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    chamadas.add({'fn': fn, ...params});
    if (fn == 'strider_block_user') bloqueado = true;
    return null;
  }

  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn == 'strider_social_profile' && params['p_id'] == 'me') {
      return {
        'name': 'Felipe Real',
        'avatar': '🏃',
        'frame': null,
        'prestige': 0,
      };
    }
    if (fn == 'strider_feed') {
      return {'items': bloqueado ? [] : posts, 'next_cursor': null};
    }
    if (fn == 'strider_post_detail') return posts.first;
    return super.pagina(fn, params);
  }
}

class RedeComentariosFake extends RedeSocialFake {
  final comentarios = <Map<String, dynamic>>[
    {
      'id': 'proprio',
      'user_id': 'me',
      'name': 'Eu',
      'avatar': '🏃',
      'body': 'Meu comentário',
    },
    {
      'id': 'terceiro',
      'user_id': 'person-1',
      'name': 'Ana',
      'avatar': '🏃',
      'body': 'Comentário de Ana',
    },
  ];

  RedeComentariosFake() {
    posts.single['comments'] = comentarios.length;
  }

  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn == 'strider_comments') {
      return {'items': comentarios, 'next_cursor': null};
    }
    return super.pagina(fn, params);
  }

  @override
  Future<Map<String, dynamic>> excluirComentario(String post, String id) async {
    chamadas.add({'delete': id});
    comentarios.removeWhere((c) => c['id'] == id);
    posts.single['comments'] = comentarios.length;
    return {'comments': comentarios.length, 'comments_preview': []};
  }
}

class CorridaFeedFake extends RedeSocialFake {
  int consultas = 0;
  bool ocultarPercurso = false, falhou = false;

  CorridaFeedFake() {
    posts.single.addAll({
      'post_type': 'activity',
      'caption': 'Corrida no parque',
      'kcal': 345,
      'splits': [
        {'m': 1000, 's': 300, 'e': 48},
      ],
    });
  }

  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn != 'strider_post_detail') return super.pagina(fn, params);
    consultas++;
    if (falhou) throw StateError('Rede indisponível');
    return {...posts.single, if (ocultarPercurso) 'route': const []};
  }
}

void main() {
  testWidgets(
    'perfil abre separado e o cartão da corrida abre a análise diretamente',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(412, 940);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      final service = CorridaFeedFake();
      addTearDown(service.eventos.close);
      await t.pumpWidget(MaterialApp(home: TelaFeed(service: service)));
      await t.pumpAndSettle();

      expect(find.text('5.25 km'), findsOneWidget);
      expect(find.text('5:00 /km'), findsOneWidget);
      expect(find.text('26min 15s'), findsOneWidget);
      expect(find.text('Ver detalhes da corrida'), findsNothing);
      expect(find.text('Abrir análise completa'), findsNothing);
      expect(find.byType(MiniRotaFeed), findsOneWidget);
      expect(service.consultas, 0);

      await t.tap(find.text('Corredora da comunidade'));
      await t.pumpAndSettle();
      expect(find.byType(PerfilCorredor), findsOneWidget);
      expect(service.consultas, 0);
      await t.pageBack();
      await t.pumpAndSettle();

      service.falhou = true;
      await t.tap(find.text('5.25 km'));
      await t.pumpAndSettle();
      expect(service.consultas, 1);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Detalhes da atividade'), findsNothing);

      service.falhou = false;
      final card = t.getRect(find.byType(CardCorrida));
      final borda = Offset(card.left + 6, card.center.dy);
      await t.tapAt(borda);
      await t.tapAt(borda);
      await t.pumpAndSettle();
      expect(service.consultas, 2);
      expect(find.text('Detalhes da atividade'), findsOneWidget);
      expect(find.byType(MiniRotaFeed), findsOneWidget);
      expect(find.text('345 kcal'), findsOneWidget);
      expect(find.text('48 m'), findsWidgets);

      await t.pageBack();
      await t.pumpAndSettle();
      service.ocultarPercurso = true;
      await t.tap(find.text('Corrida no parque'));
      await t.pumpAndSettle();
      expect(service.consultas, 3);
      expect(find.byType(MiniRotaFeed), findsNothing);
      expect(
        find.text('Trajeto não compartilhado ou indisponível'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('percurso e foto abrem pelo feed e alternam pelas miniaturas', (
    t,
  ) async {
    final service = CorridaFeedFake();
    addTearDown(service.eventos.close);
    service.posts.single['media'] = [
      {'kind': 'photo', 'path': 'assets/frames/frame_5km.png'},
    ];
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaFeed(service: service),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.byType(MiniRotaFeed));
    await t.tap(find.byType(MiniRotaFeed));
    await t.pumpAndSettle();
    final paginas = t.widget<PageView>(find.byType(PageView)).controller!;
    expect(paginas.page, 1);
    expect(find.text('Corrida no parque'), findsOneWidget);
    expect(
      t.getTopLeft(find.text('Corredora da comunidade')).dy,
      lessThan(t.getTopLeft(find.text('Corrida no parque')).dy),
    );
    await t.tap(find.byKey(const ValueKey('miniatura-0')));
    await t.pumpAndSettle();
    expect(paginas.page, 0);
    final puxador = find.byKey(const ValueKey('puxador-atividade'));
    final posicao = t.getTopLeft(puxador).dy;
    await t.drag(puxador, const Offset(0, 320));
    await t.pumpAndSettle();
    expect(t.getTopLeft(puxador).dy, greaterThan(posicao + 180));
    await t.tap(find.byKey(const ValueKey('miniatura-1')));
    await t.pumpAndSettle();
    expect(paginas.page, 1);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'grade compacta mantém métricas e anexa fotos com vídeo em tela estreita',
    (t) async {
      final service = CorridaFeedFake();
      addTearDown(service.eventos.close);
      service.posts.single['route'] = const [];
      service.posts.single['media'] = [
        {'kind': 'photo', 'path': 'assets/frames/frame_5km.png'},
        {'kind': 'video', 'path': 'video-teste.mp4'},
        {'kind': 'photo', 'path': 'assets/frames/frame_10km.png'},
        {'kind': 'photo', 'path': 'assets/frames/frame_50km.png'},
      ];
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(325, 850);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaFeed(service: service),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('4 anexos'), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(find.text('5.25 km'), findsOneWidget);
      expect(find.text('Ver detalhes da corrida'), findsNothing);
      expect(find.byType(MiniRotaFeed), findsNothing);
      expect(service.consultas, 0);

      final foto = find
          .descendant(
            of: find.byType(MidiasAtividade),
            matching: find.byType(InkWell),
          )
          .first;
      await t.ensureVisible(foto);
      await t.tap(foto);
      await t.pumpAndSettle();
      expect(find.text('Detalhes da atividade'), findsOneWidget);
      final galeria = t.widget<GaleriaCorrida>(find.byType(GaleriaCorrida));
      expect(galeria.arquivos, hasLength(4));
      expect(galeria.percurso, isNull);
      final paginas = find.byType(PageView);
      final altura = t.getSize(paginas).height;
      await t.tap(paginas);
      await t.pumpAndSettle();
      expect(t.getSize(paginas).height, greaterThan(altura));
      await t.drag(paginas, const Offset(-300, 0));
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      await t.drag(paginas, const Offset(300, 0));
      await t.pumpAndSettle();
      expect(t.widget<PageView>(paginas).controller!.page, 0);
      await t.drag(
        find.byKey(const ValueKey('puxador-atividade')),
        const Offset(0, -500),
      );
      await t.pumpAndSettle();
      await t.drag(
        find.byKey(const ValueKey('puxador-atividade')),
        const Offset(0, -390),
      );
      await t.pumpAndSettle();
      expect(find.text('345 kcal').hitTestable(), findsOneWidget);
      expect(
        find.text('Trajeto não compartilhado ou indisponível'),
        findsOneWidget,
      );
      expect(service.consultas, 1);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Somente o autor pode deslizar, cancelar ou excluir seu comentário',
    (t) async {
      final service = RedeComentariosFake();
      addTearDown(service.eventos.close);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaFeed(service: service),
        ),
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('2 Comentários'));
      await t.tap(find.text('2 Comentários'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('terceiro')), findsNothing);
      await t.drag(find.text('Comentário de Ana'), const Offset(-500, 0));
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      final swipe = find.byKey(const ValueKey('proprio'));
      await t.drag(swipe, const Offset(-500, 0));
      await t.pumpAndSettle();
      expect(find.text('Excluir comentário'), findsOneWidget);
      await t.tap(find.text('Cancelar'));
      await t.pumpAndSettle();
      expect(find.text('Meu comentário'), findsOneWidget);
      expect(service.chamadas, isEmpty);

      await t.drag(swipe, const Offset(-500, 0));
      await t.pumpAndSettle();
      await t.tap(find.text('Excluir'));
      await t.pumpAndSettle();
      expect(service.chamadas.single['delete'], 'proprio');
      expect(find.text('Meu comentário'), findsNothing);
      expect(find.text('Comentário de Ana'), findsOneWidget);
      expect(find.text('1 Comentários', skipOffstage: false), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Seguir pelo card atualiza o badge sem abrir o perfil', (
    t,
  ) async {
    final service = RedeSocialFake();
    addTearDown(service.eventos.close);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaFeed(service: service),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Seguir'));
    await t.tap(find.text('Seguir'));
    await t.pumpAndSettle();
    expect(service.actions, ['person-1:true']);
    expect(find.text('Seguir'), findsNothing);
    final seguindo = find.descendant(
      of: find.byType(BotaoSeguir),
      matching: find.text('Seguindo'),
    );
    expect(seguindo, findsOneWidget);
    expect(find.byType(PerfilCorredor), findsNothing);
    expect(find.byType(TelaPublicacaoExpandida), findsNothing);
    await t.tap(seguindo);
    await t.pumpAndSettle();
    expect(service.actions, ['person-1:true']);
    await t.tap(find.widgetWithText(TextButton, 'Deixar de seguir'));
    await t.pumpAndSettle();
    expect(service.actions.last, 'person-1:false');
  });
  testWidgets('Feed limpo abre editor dedicado e publica somente texto', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final service = RedeSocialFake();
    addTearDown(service.eventos.close);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaFeed(service: service, embedded: true),
      ),
    );
    await t.pumpAndSettle();
    expect(
      t
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Explorar'))
          .selected,
      true,
    );
    expect(find.text('FEED DE CORRIDAS'), findsNothing);
    expect(find.textContaining('CADA CORRIDA'), findsNothing);
    expect(find.textContaining('Definir cidade'), findsNothing);
    await t.tap(find.text('Escreva algo ou compartilhe um treino...'));
    await t.pumpAndSettle();
    expect(find.byType(TelaCriarPost), findsOneWidget);
    final publicarInicial = t.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Publicar'),
    );
    expect(
      publicarInicial.style!.foregroundColor!.resolve({WidgetState.disabled}),
      Colors.white60,
    );
    expect(
      t
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Publicar'))
          .onPressed,
      isNull,
    );
    await t.enterText(
      find.byType(TextField),
      'Minha rotina de treino, só texto.',
    );
    await t.pump();
    final publicarAtivo = t.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Publicar'),
    );
    expect(publicarAtivo.style!.foregroundColor!.resolve({}), Colors.black);
    expect(
      publicarAtivo.style!.backgroundColor!.resolve({}),
      const Color(0xFF20D978),
    );
    expect(
      t
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Publicar'))
          .onPressed,
      isNotNull,
    );
    await t.tap(find.text('Publicar'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Termos da comunidade'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(
      service.chamadas.where((c) => c['fn'] == 'strider_publish_social'),
      isEmpty,
    );
    await t.tap(find.text('Publicar'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Aceitar e continuar'));
    await t.pumpAndSettle();
    final request = service.chamadas.singleWhere(
      (c) => c['fn'] == 'strider_publish_social',
    );
    expect(request['p_caption'], 'Minha rotina de treino, só texto.');
    expect(request['p_media'], isEmpty);
    expect(request.containsKey('p_run'), false);
    expect(find.byType(TelaCriarPost), findsNothing);
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'Post social abre texto e comentários; atualização em tempo real atualiza contador',
    (t) async {
      final service = RedeSocialFake();
      addTearDown(service.eventos.close);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaFeed(service: service),
        ),
      );
      await t.pumpAndSettle();
      service.posts[0] = {...service.posts.first, 'likes': 8};
      service.eventos.add(null);
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(find.text('8 curtidas'), findsOneWidget);
      await t.tap(find.text('Uma história real, sem corrida vinculada.'));
      await t.pumpAndSettle();
      expect(find.byType(TelaPublicacaoExpandida), findsOneWidget);
      expect(find.text('Boa corrida!'), findsOneWidget);
      expect(find.text('DISTÂNCIA · KM'), findsNothing);
      expect(
        find.widgetWithText(TextField, 'Adicione um comentário...'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Denúncia persiste o motivo e bloqueio remove imediatamente o autor',
    (t) async {
      final service = RedeSocialFake();
      addTearDown(service.eventos.close);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaFeed(service: service),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Opções da publicação'));
      await t.pumpAndSettle();
      await t.tap(find.text('Denunciar publicação'));
      await t.pumpAndSettle();
      await t.tap(find.text('Spam ou fraude'));
      await t.pumpAndSettle();
      expect(
        service.chamadas.any(
          (c) =>
              c['fn'] == 'strider_report_post' &&
              c['p_reason'] == 'Spam ou fraude',
        ),
        true,
      );
      await t.tap(find.byTooltip('Opções da publicação'));
      await t.pumpAndSettle();
      await t.tap(find.text('Bloquear usuário'));
      await t.pumpAndSettle();
      await t.tap(find.text('Bloquear'));
      await t.pumpAndSettle();
      expect(
        find.text('Uma história real, sem corrida vinculada.'),
        findsNothing,
      );
      expect(service.bloqueado, true);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Comentários ficam acima do teclado em tela estreita', (t) async {
    final service = RedeSocialFake();
    addTearDown(service.eventos.close);
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetViewInsets);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaFeed(service: service),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('1 Comentários'));
    await t.tap(find.text('1 Comentários'));
    await t.pumpAndSettle();
    t.view.viewInsets = const FakeViewPadding(bottom: 280);
    await t.pumpAndSettle();
    expect(t.getBottomLeft(find.byType(TextField)).dy, lessThanOrEqualTo(520));
    expect(t.takeException(), isNull);
  });
}
