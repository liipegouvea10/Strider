import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/telas/tela_feed.dart';
import 'package:strider/telas/tela_amigos.dart';
import 'package:strider/social/curtidas_publicacao.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/ui/card_corrida.dart';
import 'package:strider/ui/previa_comentario.dart';
import 'package:strider/ui/botao_seguir.dart';
import 'feed_social_test.dart' show RedeSocialFake;

class LikesFake extends RedeSocialFake {
  int likeCalls = 0;
  final peopleLikes = <Map<String, dynamic>>[
    {
      'id': 'person-1',
      'name': 'Ana',
      'avatar': '🏃',
      'frame': 'km_5',
      'rank': 'Corredor',
      'following': false,
    },
    {
      'id': 'b',
      'name': 'Bia',
      'avatar': '🏃',
      'rank': 'Elite',
      'following': true,
    },
  ];
  LikesFake() {
    posts[0]['likes'] = 2;
    posts[0]['comments_preview'] = [
      {
        'id': 'c-new',
        'user_id': 'b',
        'name': 'Bia',
        'avatar': '🏃',
        'body': 'Vamos correr amanhã!',
        'created_at': DateTime.now().toIso8601String(),
      },
    ];
  }
  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn == 'strider_post_likers') {
      return {
        'items': [
          params['p_cursor'] == null ? peopleLikes.first : peopleLikes.last,
        ],
        'total': 2,
        'next_cursor': params['p_cursor'] == null
            ? {'user_id': 'person-1'}
            : null,
      };
    }
    if (fn == 'strider_social_profile' && params['p_id'] == 'person-1') {
      return {...peopleLikes.first, 'followers': 1, 'following_count': 2};
    }
    if (fn == 'strider_comments') {
      return {
        'items': [
          {
            'id': 'c-new',
            'user_id': 'b',
            'name': 'Bia',
            'avatar': '🏃',
            'body': 'Vamos correr amanhã!',
            'created_at': DateTime.now().toIso8601String(),
          },
          {
            'id': 'c-old',
            'user_id': 'person-1',
            'name': 'Ana',
            'avatar': '🏃',
            'body': 'Bom treino!',
            'created_at': DateTime.now()
                .subtract(const Duration(minutes: 5))
                .toIso8601String(),
          },
        ],
        'next_cursor': null,
      };
    }
    return super.pagina(fn, params);
  }

  @override
  Future<Map<String, dynamic>> curtir(String id, bool liked) async {
    likeCalls++;
    return {'liked': liked, 'likes': liked ? 3 : 2};
  }

  @override
  Future<void> seguir(String target, bool ativo) async {
    peopleLikes.firstWhere((p) => p['id'] == target)['following'] = ativo;
    await super.seguir(target, ativo);
  }
}

void main() {
  testWidgets('foto da publicação abre o perfil do autor', (t) async {
    final service = LikesFake();
    addTearDown(service.eventos.close);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaFeed(service: service),
      ),
    );
    await t.pumpAndSettle();

    final avatar = find
        .descendant(
          of: find.byType(CardCorrida),
          matching: find.byType(StriderAvatar),
        )
        .first;
    await t.tap(avatar);
    await t.pumpAndSettle();
    expect(
      t.widget<PerfilCorredor>(find.byType(PerfilCorredor)).id,
      'person-1',
    );
  });

  testWidgets(
    'avatar da prévia abre perfil; texto abre comentários e preserva a lista',
    (t) async {
      final service = LikesFake();
      addTearDown(service.eventos.close);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaFeed(service: service),
        ),
      );
      await t.pumpAndSettle();
      final previa = find.byType(PreviaComentario);
      await t.ensureVisible(previa);
      await t.tap(
        find.descendant(
          of: previa,
          matching: find.byTooltip('Ver perfil de Bia'),
        ),
      );
      await t.pumpAndSettle();
      expect(t.widget<PerfilCorredor>(find.byType(PerfilCorredor)).id, 'b');

      final navegador = t.state<NavigatorState>(find.byType(Navigator).first);
      navegador.pop();
      await t.pumpAndSettle();
      await t.tap(previa);
      await t.pumpAndSettle();

      final sheet = find.byType(ComentariosCorrida);
      await t.tap(
        find.descendant(
          of: sheet,
          matching: find.byTooltip('Ver perfil de Ana'),
        ),
      );
      await t.pumpAndSettle();
      expect(
        t.widget<PerfilCorredor>(find.byType(PerfilCorredor)).id,
        'person-1',
      );
      navegador.pop();
      await t.pumpAndSettle();
      expect(sheet, findsOneWidget);
      expect(find.text('Bom treino!'), findsOneWidget);
    },
  );

  testWidgets(
    'contador abre curtidas sem curtir; coração mantém ação separada',
    (t) async {
      final s = LikesFake();
      addTearDown(s.eventos.close);
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaFeed(service: s),
        ),
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('2 curtidas'));
      await t.tap(find.text('2 curtidas'));
      await t.pumpAndSettle();
      expect(find.byType(CurtidasPublicacao), findsOneWidget);
      expect(find.text('Curtidas (2)'), findsOneWidget);
      expect(s.likeCalls, 0);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pumpAndSettle();
      await t.ensureVisible(find.byTooltip('Curtir'));
      await t.tap(find.byTooltip('Curtir'));
      await t.pumpAndSettle();
      expect(s.likeCalls, 1);
      expect(find.text('3 curtidas'), findsOneWidget);
    },
  );
  testWidgets('lista de curtidas pagina, segue e abre perfil do corredor', (
    t,
  ) async {
    final s = LikesFake();
    addTearDown(s.eventos.close);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Scaffold(
          body: CurtidasPublicacao(postId: 'post-1', service: s),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Corredor'), findsOneWidget);
    await t.tap(find.byType(BotaoSeguir));
    await t.pumpAndSettle();
    expect(s.actions, ['person-1:true']);
    expect(find.text('✓ Seguindo'), findsOneWidget);
    await t.tap(find.text('Ver mais curtidas'));
    await t.pumpAndSettle();
    expect(find.text('Bia'), findsOneWidget);
    expect(find.text('Elite'), findsOneWidget);
    await t.tap(find.text('Ana'));
    await t.pumpAndSettle();
    expect(find.byType(PerfilCorredor), findsOneWidget);
  });
  testWidgets('prévia abre comentários com divisórias, horário e campo fixo', (
    t,
  ) async {
    final s = LikesFake();
    addTearDown(s.eventos.close);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaFeed(service: s),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.byType(PreviaComentario));
    await t.tap(find.byType(PreviaComentario));
    await t.pumpAndSettle();
    expect(find.byType(ComentariosCorrida), findsOneWidget);
    final sheet = find.byType(ComentariosCorrida);
    expect(
      find.descendant(of: sheet, matching: find.byType(Divider)),
      findsNWidgets(2),
    );
    expect(
      find.descendant(of: sheet, matching: find.text('Há 5 min')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: sheet,
        matching: find.widgetWithText(TextField, 'Adicione um comentário...'),
      ),
      findsOneWidget,
    );
  });
  testWidgets('interações usam tipografia forte sem ocultar compartilhamento', (
    t,
  ) async {
    final s = LikesFake();
    addTearDown(s.eventos.close);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaFeed(service: s),
      ),
    );
    await t.pumpAndSettle();
    for (final text in ['2 curtidas', '1 Comentários', 'Compartilhar']) {
      final w = t.widget<Text>(find.text(text));
      expect(w.style?.fontWeight, FontWeight.w600);
      expect(w.style?.fontFamily, 'PlusJakartaSans');
    }
    final publicacao = find.byType(CardCorrida);
    expect(publicacao, findsOneWidget);
    expect(
      find.descendant(of: publicacao, matching: find.byType(PremiumCard)),
      findsNothing,
    );

    expect(find.byTooltip('Criar publicação'), findsOneWidget);
    expect(find.text('Explorar'), findsOneWidget);
    expect(find.text('Seguindo'), findsOneWidget);
  });
}
