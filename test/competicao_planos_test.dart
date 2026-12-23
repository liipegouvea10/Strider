import 'dart:async';
import 'package:flutter/material.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:strider/servico_assinatura.dart';
import 'package:strider/servico_competicao.dart';
import 'package:strider/telas/tela_planos.dart';
import 'package:strider/telas/tela_ranking.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/ui/molduras_clan.dart';

class FakeCompetition extends ServicoCompeticao {
  Map<String, dynamic> last = {};
  List<Map<String, dynamic>> items = [];
  PlanoStrider planoAtual = const PlanoStrider();
  @override
  Future<PlanoStrider> plano() async => planoAtual;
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

class FakeClansRanking extends FakeCompetition {
  String? rpcRanking;
  final offsets = <int>[];

  @override
  Future<Map<String, dynamic>> ler(
    String rpc, [
    Map<String, dynamic> params = const {},
  ]) async {
    rpcRanking = rpc;
    if (rpc != 'strider_clans_ranking_by_activity') {
      return super.ler(rpc, params);
    }
    last = params;
    final offset = params['p_offset'] as int;
    offsets.add(offset);
    return {
      'items': [
        if (offset == 0)
          {
            'id': 'coletivo',
            'name': 'Coletivo da Serra',
            'position': 1,
            'km': 42.5,
            'seconds': 12300,
            'runs': 8,
            'equipped_clan_frame': 'clan_pulso',
            'joined': false,
          }
        else
          {
            'id': 'litoral',
            'name': 'Equipe do Litoral',
            'position': 26,
            'km': 0,
            'seconds': 0,
            'runs': 0,
            'joined': false,
          },
      ],
      'next_offset': offset == 0 ? 25 : null,
    };
  }
}

class FakeGateway implements GatewayAssinatura {
  int calls = 0;
  int restores = 0, refreshes = 0;
  bool available = false;
  SituacaoAssinatura? assinatura;
  final compras = <(String, bool)>[];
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
  Future<SituacaoAssinatura?> situacao(String plano) async => assinatura;

  @override
  Future<ResultadoCompra> comprar(String plano, {bool upgrade = false}) async {
    calls++;
    compras.add((plano, upgrade));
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
      expect(find.text('Clãs'), findsNothing);
      expect(service.last['p_period'], 'month');
      expect(service.last['p_activity'], 'all');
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
      expect(find.text('Atividades'), findsOneWidget);
      expect(find.text('Caminhada'), findsNothing);
      expect(find.text('Modalidade'), findsNothing);
      await tester.tap(find.text('Diário'));
      await tester.pumpAndSettle();
      expect(service.last['p_period'], 'month');
      await tester.tap(find.text('Aplicar Filtros'));
      await tester.pumpAndSettle();
      expect(service.last['p_period'], 'day');
      expect(service.last['p_activity'], 'all');
      expect(find.text('Diário • Maior Distância'), findsOneWidget);
    },
  );
  testWidgets('Clãs lista equipes de todo o Strider e carrega mais equipes', (
    t,
  ) async {
    final service = FakeClansRanking();
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaRanking(soClas: true, service: service),
      ),
    );
    await t.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Placar de clãs'), findsOneWidget);
    expect(service.rpcRanking, 'strider_clans_ranking_by_activity');
    expect(service.last, {
      'p_period': 'month',
      'p_metric': 'distance',
      'p_activity': 'all',
      'p_offset': 0,
    });
    expect(find.text('Seu clã'), findsNothing);
    expect(find.text('Você · Corredor'), findsNothing);
    expect(find.text('Coletivo da Serra'), findsOneWidget);
    expect(find.text('42.50 km'), findsOneWidget);
    expect(find.byType(AvatarClan), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);

    await t.tap(find.text('Carregar mais clãs'));
    await t.pumpAndSettle();
    expect(service.offsets, [0, 25]);
    expect(find.text('Coletivo da Serra'), findsOneWidget);
    expect(find.text('Equipe do Litoral'), findsOneWidget);
    expect(find.text('0.00 km'), findsOneWidget);
    expect(find.text('#26'), findsOneWidget);

    await t.tap(find.text('Filtrar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Semanal'));
    await t.tap(find.text('Atividades'));
    await t.tap(find.text('Aplicar Filtros'));
    await t.pumpAndSettle();
    expect(service.last, {
      'p_period': 'week',
      'p_metric': 'runs',
      'p_activity': 'all',
      'p_offset': 0,
    });
    expect(find.text('8 atividades'), findsOneWidget);
    expect(find.text('Equipe do Litoral'), findsNothing);

    expect(find.text('Global'), findsNothing);
    expect(service.rpcRanking, 'strider_clans_ranking_by_activity');
  });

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
      expect(tester.widget<PremiumCard>(linha).borderColor, Colors.transparent);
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
  test(
    'troca Android só substitui o PRO 1 ativo com cobrança proporcional',
    () {
      CustomerInfo conta(Store loja, List<String> ativos) {
        final pro1 = EntitlementInfo(
          'strider_pro1',
          true,
          false,
          '2026-12-18',
          '2026-12-18',
          'strider_pro1:monthly',
          true,
          store: loja,
          unsubscribeDetectedAt: '2026-12-19',
        );
        return CustomerInfo(
          EntitlementInfos({'strider_pro1': pro1}, {'strider_pro1': pro1}),
          const {},
          ativos,
          const [],
          const [],
          '',
          'corredor',
          const {},
          '',
        );
      }

      final pro1 = conta(Store.playStore, ['strider_pro1:monthly']);
      final troca = mudancaAndroidParaPro2(pro1, 'strider_pro1:monthly');
      expect(troca?.oldProductIdentifier, 'strider_pro1');
      expect(troca?.replacementMode, StoreReplacementMode.chargeProratedPrice);
      expect(mudancaAndroidParaPro2(pro1, 'outro'), isNull);
      expect(
        mudancaAndroidParaPro2(conta(Store.playStore, []), 'strider_pro1'),
        isNull,
      );
      expect(
        mudancaAndroidParaPro2(
          conta(Store.playStore, ['strider_pro1', 'strider_pro2']),
          'strider_pro1',
        ),
        isNull,
      );
      expect(
        mudancaAndroidParaPro2(
          conta(Store.appStore, ['strider_pro1']),
          'strider_pro1',
        ),
        isNull,
      );
    },
  );

  testWidgets(
    'PRO 1 sem renovação exibe aviso e abre troca em vez de nova assinatura',
    (tester) async {
      final gateway = FakeGateway()
        ..available = true
        ..assinatura = SituacaoAssinatura(
          renovacaoDesativada: true,
          venceEm: DateTime(2026, 12, 22),
          podeMudarParaPro2: true,
        );
      final servico = FakeCompetition()
        ..planoAtual = const PlanoStrider(id: 'pro1');
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaPlanos(gateway: gateway, service: servico),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Renovação desativada'), findsOneWidget);
      expect(find.text('Ativo até 22/12/2026'), findsOneWidget);
      expect(find.text('GERENCIAR'), findsNothing);

      final troca = find.text('Mudar para PRO 2');
      await tester.scrollUntilVisible(troca.hitTestable(), 160);
      await tester.pumpAndSettle();
      await tester.tap(troca);
      await tester.pumpAndSettle();
      final confirmar = find.text('MUDAR PELA GOOGLE PLAY');
      await tester.scrollUntilVisible(confirmar.hitTestable(), 150);
      await tester.pumpAndSettle();
      await tester.tap(confirmar);
      await tester.pumpAndSettle();
      expect(gateway.compras, [('pro2', true)]);
      expect(gateway.refreshes, 1);
      expect(
        find.textContaining('Aguardando confirmação dos benefícios'),
        findsOneWidget,
      );
      expect(find.textContaining('Plano confirmado: Pro 1'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'MUDAR PELA GOOGLE PLAY'),
            )
            .onPressed,
        isNull,
      );

      servico.planoAtual = const PlanoStrider(id: 'pro2');
      gateway.assinatura = null;
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Plano Pro 2 (Atual)'), -150);
      expect(find.text('Plano Pro 2 (Atual)'), findsOneWidget);
      expect(find.text('Mudar para PRO 2'), findsNothing);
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
    final botoes = find.widgetWithText(FilledButton, 'Assinar');
    expect(botoes, findsNWidgets(2));
    final primeiro = tester.widget<FilledButton>(botoes.first);
    final segundo = tester.widget<FilledButton>(botoes.last);
    expect(primeiro.style, segundo.style);
    expect(primeiro.style?.backgroundColor?.resolve({}), StriderUI.activeText);
    expect(tester.getSize(botoes.first), tester.getSize(botoes.last));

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
  testWidgets('botões dos planos ficam alinhados quando cabem lado a lado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(460, 850);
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
    final botoes = find.widgetWithText(FilledButton, 'Assinar');
    expect(botoes, findsNWidgets(2));
    expect(
      tester.getTopLeft(botoes.first).dx,
      lessThan(tester.getTopLeft(botoes.last).dx),
    );
    expect(
      tester.getTopLeft(botoes.first).dy,
      closeTo(tester.getTopLeft(botoes.last).dy, .01),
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
