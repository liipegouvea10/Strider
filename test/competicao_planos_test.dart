import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:strider/servico_assinatura.dart';
import 'package:strider/servico_competicao.dart';
import 'package:strider/telas/tela_planos.dart';
import 'package:strider/telas/tela_ranking.dart';
import 'package:strider/ui/strider_ui.dart';

class FakeCompetition extends ServicoCompeticao {
  Map<String, dynamic> last = {};
  List<Map<String, dynamic>> items = [];
  @override
  Future<PlanoStrider> plano() async => const PlanoStrider();
  @override
  Future<Map<String, dynamic>> ler(
    String rpc, [
    Map<String, dynamic> params = const {},
  ]) async {
    last = params;
    return {
      'items': items,
      'clans': <Map>[],
      'me': {
        'position': 11,
        'name': 'Corredor',
        'avatar': '🏃',
        'frame': 'Padrao',
        'km': 5,
        'seconds': 1500,
        'runs': 1,
      },
    };
  }
}

class FakeGateway implements GatewayAssinatura {
  int calls = 0;
  int restores = 0, refreshes = 0;
  bool available = false;
  Completer<ResultadoCompra>? purchase;
  @override
  Future<List<ProdutoAssinatura>> produtos() async => available
      ? [
          const ProdutoAssinatura(
            plano: 'pro1',
            preco: '€ 7,99',
            id: 'native-pro1',
          ),
          const ProdutoAssinatura(
            plano: 'pro2',
            preco: '€ 14,99',
            id: 'native-pro2',
          ),
        ]
      : [];
  @override
  Future<void> restaurar() async {
    restores++;
  }

  @override
  Future<void> atualizar() async {
    refreshes++;
  }

  @override
  Future<void> gerenciar() async {}
  @override
  Future<ResultadoCompra> comprar(String plano) async {
    calls++;
    return purchase?.future ?? ResultadoCompra.confirmadaNaLoja;
  }
}

void main() {
  testWidgets(
    'ranking mantém posição fora do top 10 e envia filtros corretos',
    (tester) async {
      final service = FakeCompetition();
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaRanking(service: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(service.last['p_scope'], 'global');
      expect(service.last['p_period'], 'month');
      expect(find.text('Mensal • Maior Distância'), findsOneWidget);
      expect(find.text('Você · Corredor'), findsOneWidget);
      expect(find.text('#11'), findsOneWidget);
      await tester.tap(find.text('Seguindo'));
      await tester.pumpAndSettle();
      expect(service.last['p_scope'], 'following');
      await tester.tap(find.text('Filtrar'));
      await tester.pumpAndSettle();
      expect(find.text('Pace'), findsNothing);
      expect(find.text('Tempo ativo'), findsOneWidget);
      expect(find.text('Corridas'), findsOneWidget);
      await tester.tap(find.text('Diário'));
      await tester.pumpAndSettle();
      expect(service.last['p_period'], 'month');
      await tester.tap(find.text('Aplicar Filtros'));
      await tester.pumpAndSettle();
      expect(service.last['p_period'], 'day');
      expect(find.text('Diário • Maior Distância'), findsOneWidget);
    },
  );
  testWidgets('pódio e mês aparecem no ranking em tela estreita', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final service = FakeCompetition()
      ..items = [
        for (var i = 1; i <= 4; i++)
          {
            'position': i,
            'name': 'Atleta $i',
            'avatar': '🏃',
            'km': 100 - i,
            'seconds': 1800,
            'runs': 1,
          },
      ];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: StriderUI.theme,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: TelaRanking(service: service),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final agora = DateTime.now().toUtc().subtract(const Duration(hours: 3));
    final mes = MaterialLocalizations.of(
      tester.element(find.byType(TelaRanking)),
    ).formatMonthYear(agora);
    expect(find.text(mes), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('99.00 km')).style?.color,
      Colors.white,
    );
    final lista = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    for (final (index, color) in const [
      Color(0xFFFFD77D),
      Color(0xFFD5DDE9),
      Color(0xFFE4A683),
    ].indexed) {
      final nome = find.text('Atleta ${index + 1}');
      await tester.scrollUntilVisible(nome, 70, scrollable: lista);
      final linha = find.ancestor(of: nome, matching: find.byType(PremiumCard));
      final trofeu = find.descendant(
        of: linha,
        matching: find.byIcon(Icons.emoji_events_rounded),
      );
      expect(tester.widget<Text>(nome).style?.color, color);
      expect(tester.widget<Icon>(trofeu).color, color);
    }
    final quarto = find.text('Atleta 4');
    await tester.scrollUntilVisible(quarto, 70, scrollable: lista);
    expect(
      find.descendant(
        of: find.ancestor(of: quarto, matching: find.byType(PremiumCard)),
        matching: find.byIcon(Icons.emoji_events_rounded),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'checkout sem produtos nativos não cobra nem oferece métodos externos',
    (tester) async {
      final gateway = FakeGateway();
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaCheckout(plan: 'pro1', gateway: gateway),
        ),
      );
      await tester.pumpAndSettle();
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'ASSINAR PELA LOJA'),
      );
      expect(button.onPressed, isNotNull);
      expect(find.text('R\$ 9,90/mês'), findsOneWidget);
      await tester.tap(find.text('ASSINAR PELA LOJA'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('A loja ainda não disponibilizou'),
        findsOneWidget,
      );
      expect(find.text('Pix'), findsNothing);
      expect(find.text('Cartão de Crédito'), findsNothing);
      expect(gateway.calls, 0);
    },
  );
  testWidgets(
    'preço da loja, compra única e confirmação somente pelo servidor',
    (tester) async {
      final gateway = FakeGateway()
        ..available = true
        ..purchase = Completer<ResultadoCompra>();
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaCheckout(
            plan: 'pro1',
            gateway: gateway,
            service: FakeCompetition(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('€ 7,99/mês'), findsOneWidget);
      await tester.tap(find.text('ASSINAR PELA LOJA'));
      await tester.pump();
      expect(gateway.calls, 1);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'CONFIRMANDO…'),
            )
            .onPressed,
        isNull,
      );
      gateway.purchase!.complete(ResultadoCompra.confirmadaNaLoja);
      await tester.pumpAndSettle();
      expect(gateway.refreshes, 1);
      expect(
        find.textContaining('Aguardando confirmação dos benefícios'),
        findsOneWidget,
      );
      expect(find.textContaining('Plano confirmado:'), findsNothing);
    },
  );
  testWidgets('restauração explícita consulta servidor', (tester) async {
    final gateway = FakeGateway();
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaPlanos(gateway: gateway, service: FakeCompetition()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Gerenciar assinatura e termos'),
      300,
    );
    await tester.tap(find.text('Gerenciar assinatura e termos'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('RESTAURAR COMPRAS'), 300);
    await tester.ensureVisible(
      find.widgetWithText(OutlinedButton, 'RESTAURAR COMPRAS'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('RESTAURAR COMPRAS'));
    await tester.pumpAndSettle();
    expect(gateway.restores, 1);
    expect(gateway.refreshes, 1);
  });
  test('gerenciamento aceita somente as lojas e bloqueia checkout externo', () {
    expect(
      urlGerenciamentoNativo(
        'https://billing.stripe.com/x',
        TargetPlatform.iOS,
      ).host,
      'apps.apple.com',
    );
    expect(
      urlGerenciamentoNativo(
        'https://apps.apple.com.evil.test/account/subscriptions',
        TargetPlatform.android,
      ).host,
      'play.google.com',
    );
    expect(
      urlGerenciamentoNativo(
        'https://play.google.com/store/account/subscriptions?sku=plan',
        TargetPlatform.android,
      ).query,
      'sku=plan',
    );
  });
  testWidgets('cards a 390 pixels mantêm botões de assinatura empilhados', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaPlanos(service: FakeCompetition(), gateway: FakeGateway()),
      ),
    );
    await tester.pumpAndSettle();
    final botoes = find.widgetWithText(FilledButton, 'ASSINAR');
    expect(botoes, findsNWidgets(2));
    expect(
      tester.getTopLeft(botoes.first).dx,
      closeTo(tester.getTopLeft(botoes.last).dx, .01),
    );
    expect(
      tester.getBottomRight(botoes.first).dy,
      lessThan(tester.getTopLeft(botoes.last).dy),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('planos cabem em 320 pixels com fonte ampliada', (tester) async {
    tester.view.physicalSize = const Size(320, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: TelaPlanos(service: FakeCompetition(), gateway: FakeGateway()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Pro 2'), 350);
    expect(tester.takeException(), isNull);
  });
}
