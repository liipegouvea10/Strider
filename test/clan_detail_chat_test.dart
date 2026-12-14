import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/telas/telas_social.dart';
import 'package:strider/telas/detalhes_clan.dart';
import 'package:strider/ui/strider_ui.dart';
import 'clans_publicos_clock_test.dart' show GrupoFake;

class ChatFake extends GrupoFake {
  bool member = true, allowed = false;
  int reads = 0;
  final periods = <String>[];
  final messages = <Map<String, dynamic>>[];
  final ids = <String>{};
  @override
  Map<String, dynamic> get group => {
    ...super.group,
    'joined': member || leader,
  };
  @override
  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn == 'strider_clan_challenge_check') return {'allowed': allowed};
    if (fn == 'strider_clan_chat') {
      reads++;
      return {'items': List.of(messages)};
    }
    return super.pagina(fn, params);
  }

  @override
  Future<int> contarMensagensNaoLidasClan(
    String clan, {
    DateTime? lidaEm,
    String? ultimaMensagem,
  }) async => messages.where((m) {
    if (m['kind'] != 'message' || m['sender_id'] == owner) return false;
    if (lidaEm == null) return true;
    final data = DateTime.parse(m['created_at']);
    return data.isAfter(lidaEm) ||
        (data.isAtSameMomentAs(lidaEm) &&
            (m['id'] as String).compareTo(ultimaMensagem!) > 0);
  }).length;

  @override
  Future<dynamic> chamar(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    if (fn == 'strider_clan_ranking') periods.add(params['p_period']);
    if (fn == 'strider_clan_send_message') {
      if (ids.add(params['p_id'])) {
        messages.add({
          'id': params['p_id'],
          'sender_id': owner,
          'name': 'Integrante',
          'avatar': '🏃',
          'kind': 'message',
          'body': params['p_body'],
          'created_at': DateTime.now().toIso8601String(),
        });
      }
      events.add(null);
      return null;
    }
    return super.chamar(fn, params);
  }
}

void main() {
  setUpAll(() async {
    for (final family in ['BarlowCondensed', 'PlusJakartaSans']) {
      final loader = FontLoader(family);
      for (final weight in [
        'Regular',
        'Medium',
        'SemiBold',
        'Bold',
        'ExtraBold',
      ]) {
        loader.addFont(
          rootBundle.load('assets/fonts/sport/$family-$weight.ttf'),
        );
      }
      await loader.load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  Future<void> open(WidgetTester t, ChatFake s, {GlobalKey? capture}) async {
    addTearDown(s.events.close);
    await t.pumpWidget(
      RepaintBoundary(
        key: capture,
        child: MaterialApp(
          theme: StriderUI.theme,
          debugShowCheckedModeBanner: false,
          home: TelaClan(clan: Map.from(s.group), service: s),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'clean overview keeps real metrics, tabs and moves management to top',
    (t) async {
      await t.binding.setSurfaceSize(const Size(390, 1000));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final s = ChatFake()..leader = true;
      final key = GlobalKey();
      await open(t, s, capture: key);
      expect(find.text('Relâmpagos RJ'), findsWidgets);
      expect(find.text('Estatísticas do Clã'), findsOneWidget);
      expect(find.text('Placar'), findsOneWidget);
      expect(find.text('Chat do Clã'), findsNothing);
      expect(find.byTooltip('Chat do Clã'), findsOneWidget);
      expect(find.text('Membros'), findsOneWidget);
      expect(find.text('Sair do Clã'), findsNothing);
      expect(find.text('Aceitar'), findsNothing);
      await t.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('build/qa/clan-detalhes.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(png!.buffer.asUint8List());
        image.dispose();
      });
      expect(find.text('Ver médias detalhadas'), findsNothing);
      expect(find.text('Média de km por integrante'), findsNothing);
      await t.tap(find.text('Total de km'));
      await t.pumpAndSettle();
      expect(find.text('Média de km por integrante'), findsOneWidget);
      expect(find.text('Melhor ritmo do clã'), findsOneWidget);
      expect(find.text('Placar'), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Placar'), findsOneWidget);
      expect(find.text('Membros'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('members see requests read-only in the central', (t) async {
    final s = ChatFake();
    await open(t, s);
    await t.tap(find.byTooltip('Central do Clã'));
    await t.pumpAndSettle();
    await t.tap(find.text('Solicitações Recebidas'));
    await t.pumpAndSettle();
    expect(
      t
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Aceitar'))
          .onPressed,
      isNull,
    );
    expect(
      t
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Recusar'),
          )
          .onPressed,
      isNull,
    );
    expect(s.actionsClan, isEmpty);
  });
  testWidgets(
    'period selection queries ranking and roster preserves membership',
    (t) async {
      final s = ChatFake();
      await open(t, s);
      await t.scrollUntilVisible(
        find.text('Diário'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.text('Diário'));
      await t.pumpAndSettle();
      expect(s.periods, contains('day'));
      await t.tap(find.text('Membros'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('Ana'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('♛ Líder'), findsOneWidget);
      expect(find.text('Aspirante'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('duel preflight blocks exhausted quota before opening invite', (
    t,
  ) async {
    final s = ChatFake();
    await open(t, s);
    await t.scrollUntilVisible(
      find.byTooltip('Desafiar para Duelo'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.byTooltip('Desafiar para Duelo'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Desafiar para Duelo'));
    await t.pumpAndSettle();
    expect(find.textContaining('Você atingiu o limite'), findsOneWidget);
    expect(find.text('ENVIAR CONVITE'), findsNothing);
  });
  testWidgets(
    'member chat sends once and receives changes without leaving the tab',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final s = ChatFake()
        ..messages.add({
          'id': 'system',
          'kind': 'run_finished',
          'name': 'Sistema',
          'created_at': DateTime.now().toIso8601String(),
        });
      await open(t, s);
      await t.tap(find.byTooltip('Chat do Clã'));
      await t.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Sistema'), findsNothing);
      await t.enterText(find.byType(TextField), 'Treino concluído!');
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Enviar mensagem'));
      await t.pumpAndSettle();
      await t.tap(find.text('Aceitar e continuar'));
      await t.pumpAndSettle();
      expect(s.ids.length, 1);
      expect(find.text('Treino concluído!'), findsOneWidget);
      s.messages.add({
        'id': 'reply',
        'sender_id': 'a',
        'name': 'Ana',
        'avatar': '🏃',
        'kind': 'message',
        'body': 'Parabéns!',
        'created_at': DateTime.now().toIso8601String(),
      });
      s.events.add(null);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      expect(find.text('Parabéns!'), findsOneWidget);
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      expect(find.byType(ChatClan), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('chat badge counts new messages and remembers the read point', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final s = ChatFake();
    await open(t, s);
    Badge badge() => t.widget<Badge>(
      find.descendant(
        of: find.byTooltip('Chat do Clã'),
        matching: find.byType(Badge),
      ),
    );
    void message(String id, String sender, String kind) {
      s.messages.add({
        'id': id,
        'sender_id': sender,
        'kind': kind,
        'body': id,
        'created_at': '2026-12-01T17:00:00Z',
      });
    }

    Future<void> notify() async {
      s.events.add(null);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
    }

    expect(badge().isLabelVisible, isFalse);
    message('01', 'ana', 'message');
    await notify();
    expect((badge().label as Text).data, '1');
    message('02', 'ana', 'message');
    message('03', s.owner, 'message');
    message('04', 'ana', 'run_finished');
    await notify();
    expect((badge().label as Text).data, '2');
    await t.tap(find.byTooltip('Chat do Clã'));
    await t.pumpAndSettle();
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    expect(badge().isLabelVisible, isFalse);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaClan(clan: Map.from(s.group), service: s),
      ),
    );
    await t.pumpAndSettle();
    expect(badge().isLabelVisible, isFalse);
    message('05', 'ana', 'message');
    await notify();
    expect((badge().label as Text).data, '1');
  });

  testWidgets('visitor cannot access chat or group management', (t) async {
    final s = ChatFake()..member = false;
    await open(t, s);
    expect(find.byTooltip('Central do Clã'), findsNothing);
    expect(find.byTooltip('Chat do Clã'), findsNothing);
    expect(find.byType(ChatClan), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(s.reads, 0);
  });
  testWidgets('narrow clan overview and keyboard keep content accessible', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(320, 720));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final s = ChatFake();
    await open(t, s);
    await t.tap(find.byTooltip('Chat do Clã'));
    await t.pumpAndSettle();
    t.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Mensagem com teclado aberto');
    await t.pumpAndSettle();
    expect(find.byTooltip('Enviar mensagem'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
