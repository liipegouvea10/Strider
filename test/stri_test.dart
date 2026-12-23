import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:strider/conquistas_recentes.dart';
import 'package:strider/servico_armazenamento.dart';
import 'package:strider/telas/tela_conquistas.dart';
import 'package:strider/telas/hierarquia_patentes.dart';
import 'package:strider/ui/grafico_evolucao_corridas.dart';
import 'package:strider/telas/tela_dashboard.dart';
import 'package:strider/telas/tela_estante_trofeus.dart';
import 'package:strider/ui/minha_conta.dart';
import 'package:strider/stri/historico_stri.dart';
import 'package:strider/modelos/progressao_corrida.dart';
import 'package:strider/stri/guia_strider.dart';
import 'package:strider/stri/respostas_stri.dart';
import 'package:strider/stri/tela_stri.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'histórico preserva respostas e atalhos por conta e pode ser apagado',
    () async {
      final resposta = responderStri(
        'Qual é meu treino de hoje?',
        const ContextoStri(treino: 'Corrida leve às 07:30.'),
      );
      final conta = HistoricoStri('conta-a');
      await conta.salvar([
        (pergunta: 'Qual é meu treino de hoje?', resposta: resposta),
      ]);
      final restaurada = (await HistoricoStri('conta-a').carregar()).single;
      expect(restaurada.resposta.texto, contains('07:30'));
      expect(
        restaurada.resposta.topicos.single.destino,
        DestinoStri.proximoTreino,
      );
      expect(await HistoricoStri('conta-b').carregar(), isEmpty);
      await conta.apagar();
      expect(await HistoricoStri('conta-a').carregar(), isEmpty);
    },
  );

  test('responde pelo contexto da conta e oferece a tela correspondente', () {
    final resposta = responderStri(
      'Quanto falta pra próxima patente?',
      const ContextoStri(progressao: ProgressaoCorrida(kmCarreira: 42.5)),
    );
    expect(resposta.texto, contains('57,5 km'));
    expect(resposta.topicos.single.destino, DestinoStri.patentes);

    final treino = responderStri(
      'Qual é meu treino de hoje?',
      const ContextoStri(treino: 'Corrida leve às 07:30.'),
    );
    expect(treino.texto, contains('07:30'));
    expect(treino.topicos.single.destino, DestinoStri.proximoTreino);

    final sync = responderStri(
      'Minha corrida já sincronizou?',
      const ContextoStri(sincronizacao: 'Aguarda envio.'),
    );
    expect(sync.texto, 'Aguarda envio.');
    expect(sync.topicos.single.destino, DestinoStri.atividades);
  });

  test('bloqueia ofensas disfarçadas e aceita relato para denunciar', () {
    const contexto = ContextoStri();
    expect(responderStri('Você é um 1d10t4', contexto).bloqueada, isTrue);
    expect(responderStri('você é f.d.p', contexto).bloqueada, isTrue);
    expect(
      responderStri('Me xingaram, vai se foder', contexto).bloqueada,
      isTrue,
    );
    expect(responderStri('Eu vou te matar', contexto).bloqueada, isTrue);
    final relato = responderStri(
      'Me xingaram de "idiota". Como denuncio?',
      contexto,
    );
    expect(relato.bloqueada, isFalse);
    expect(relato.topicos.single.titulo, 'Denunciar ou bloquear');
    expect(responderStri('Explique como fazer pão', contexto).topicos, isEmpty);
  });

  testWidgets('Início exibe a dica uma vez e Perfil navega pelas quatro abas', (
    t,
  ) async {
    const tts = MethodChannel('flutter_tts');
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(tts, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(tts, null));
    final bancoAnterior = databaseFactoryFfi;
    final pasta = await t.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
      final pasta = await Directory.systemTemp.createTemp('strider_dica_');
      await databaseFactory.setDatabasesPath(pasta.path);
      await Supabase.initialize(
        url: 'https://strider-test.invalid',
        publishableKey: 'test-key',
        authOptions: const FlutterAuthClientOptions(
          localStorage: EmptyLocalStorage(),
          autoRefreshToken: false,
          detectSessionInUri: false,
        ),
      );
      await ServicoArmazenamento.carregarDados();
      return pasta;
    });
    addTearDown(() async {
      await Supabase.instance.dispose();
      await ServicoArmazenamento.fechar();
      databaseFactory = bancoAnterior;
      await pasta!.delete(recursive: true);
    });

    Future<void> abrirInicio() async {
      await t.runAsync(() async {
        await t.pumpWidget(
          MaterialApp(theme: StriderUI.theme, home: const TelaDashboard()),
        );
        for (
          var i = 0;
          i < 5 &&
              find
                  .text('Entre na sua conta para ver as publicações.')
                  .evaluate()
                  .isEmpty;
          i++
        ) {
          await ServicoArmazenamento.carregarDados();
          await t.pump();
        }
      });
      await t.pumpAndSettle();
    }

    await abrirInicio();
    expect(find.text('SUA SEMANA'), findsNothing);
    expect(
      find.text('Entre na sua conta para ver as publicações.'),
      findsOneWidget,
    );
    expect(find.byType(DicaStri), findsOneWidget);
    expect(find.byType(ConviteProStrider), findsNothing);
    expect(
      (await SharedPreferences.getInstance()).getBool('stri_dica_vista'),
      isTrue,
    );
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();

    await abrirInicio();
    expect(find.byType(DicaStri), findsNothing);

    final logo = find.byWidgetPredicate(
      (widget) => widget is Image && widget.semanticLabel == 'Strider',
    );
    final loja = find.byIcon(Icons.shopping_bag_outlined);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    for (final (largura, tamanho) in [(390.0, 26.0), (320.0, 24.0)]) {
      t.view.physicalSize = Size(largura, 850);
      await t.pumpAndSettle();
      expect(IconTheme.of(t.element(loja)).size, tamanho);
      expect(t.getCenter(logo).dx, closeTo(largura / 2, 1));
      expect(t.getRect(loja).left, greaterThan(t.getRect(logo).right));
      expect(t.takeException(), isNull);
    }
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
    await t.pumpAndSettle();

    final abrirTreino = find.byTooltip('Iniciar atividade GPS');
    await t.runAsync(() async {
      await t.tap(abrirTreino);
      await ServicoArmazenamento.carregarTreinoEmAndamento('visitante');
    });
    await t.pumpAndSettle();
    final corrida = find.widgetWithText(ListTile, 'Corrida livre');
    final ciclismo = find.widgetWithText(ListTile, 'Ciclismo');
    expect(find.widgetWithText(ListTile, 'Caminhada'), findsNothing);
    expect(find.text('Corra, caminhe ou alterne os dois.'), findsOneWidget);
    expect(t.widget<ListTile>(corrida).selected, isTrue);
    expect(t.widget<ListTile>(ciclismo).selected, isFalse);
    await t.tap(ciclismo);
    await t.pumpAndSettle();
    expect(t.widget<ListTile>(corrida).selected, isFalse);
    expect(t.widget<ListTile>(ciclismo).selected, isTrue);
    expect(find.text('Continuar'), findsOneWidget);
    Navigator.of(t.element(find.text('Escolha seu treino'))).pop();
    await t.pumpAndSettle();

    await t.tap(find.byTooltip('Fale com o Stri'));
    await t.pumpAndSettle();
    expect(find.byType(TelaStri), findsOneWidget);
    Navigator.of(t.element(find.byType(TelaStri))).pop();
    await t.pumpAndSettle();

    await t.binding.setSurfaceSize(const Size(430, 850));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpAndSettle();
    await t.tap(find.text('Perfil'));
    await t.pumpAndSettle();
    final semana = find.text('Sua semana');
    expect(semana, findsOneWidget);
    await t.tap(semana);
    await t.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Sua semana'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(
      t
          .widget<GraficoDistanciaSemanal>(find.byType(GraficoDistanciaSemanal))
          .semanas,
      hasLength(8),
    );
    final seloPatente = find.byTooltip('Patente e progresso · Aspirante');
    await t.tap(seloPatente);
    await t.pumpAndSettle();
    final painelPatente = find.text('SUA PATENTE').hitTestable();
    expect(painelPatente, findsOneWidget);
    await t.tap(painelPatente);
    await t.pumpAndSettle();
    expect(find.byType(HierarquiaPatentes), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();

    Finder aba(String titulo) => find.descendant(
      of: find.byType(PinnedHeaderSliver),
      matching: find.text(titulo),
    );

    await t.tap(aba('Atividades'));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Sua semana'), findsNothing);

    await t.tap(aba('Troféus'));
    await t.pump();
    expect(find.byType(TelaConquistas), findsOneWidget);
    await t.runAsync(() async {
      await ConquistasRecentes.para(ServicoArmazenamento.contaAtual).carregar();
    });
    await t.pump();
    expect(find.widgetWithText(ChoiceChip, 'Todas'), findsOneWidget);
    expect(find.byType(TelaEstanteTrofeus), findsNothing);

    await t.tap(find.widgetWithText(ListTile, 'Estante de troféus'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    final estante = find.byType(TelaEstanteTrofeus);
    expect(estante, findsOneWidget);
    Navigator.of(t.element(estante)).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(TelaConquistas), findsOneWidget);
    t.platformDispatcher.textScaleFactorTestValue = 1.7;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.binding.setSurfaceSize(const Size(320, 760));
    await t.pumpAndSettle();
    await t.tap(aba('Mais'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);

    final clas = find.widgetWithText(ListTile, 'Clãs');
    await Scrollable.ensureVisible(t.element(clas), alignment: .65);
    await t.pumpAndSettle();
    expect(aba('Mais').hitTestable(), findsOneWidget);
    await t.tap(clas.hitTestable());
    await t.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Clãs'), findsOneWidget);
    expect(find.text('Explorar clãs'), findsOneWidget);
    expect(find.text('Placar de clãs'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Início'));
    await t.pumpAndSettle();
    await t.binding.setSurfaceSize(const Size(430, 850));
    t.platformDispatcher.clearTextScaleFactorTestValue();
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Minha conta'));
    await t.pumpAndSettle();
    final meuCla = find.widgetWithText(ListTile, 'Meu clã');
    await t.scrollUntilVisible(meuCla, 180);
    await t.tap(meuCla);
    await t.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Clãs'), findsOneWidget);
    expect(find.text('Explorar clãs'), findsOneWidget);
    expect(find.text('Placar de clãs'), findsOneWidget);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  });

  testWidgets('reabre a conversa e só apaga depois de confirmar', (
    tester,
  ) async {
    final historico = HistoricoStri('teste');
    await historico.salvar([
      (
        pergunta: 'Minha pergunta anterior',
        resposta: const RespostaStri('Resposta anterior'),
      ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaStri(
          conta: 'teste',
          contexto: (_) async => const ContextoStri(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Minha pergunta anterior'), findsOneWidget);
    final apagar = find.byTooltip('Apagar conversa e começar novo tópico');
    await tester.tap(apagar);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('Resposta anterior'), findsOneWidget);
    await tester.tap(apagar);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apagar'));
    await tester.pumpAndSettle();
    expect(find.text('Resposta anterior'), findsNothing);
    expect(await historico.carregar(), isEmpty);
  });

  testWidgets('manual ensina e a linha do tópico leva direto à rota', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    DestinoStri? destino;
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                destino = await showModalBottomSheet<DestinoStri>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => FractionallySizedBox(
                    heightFactor: .94,
                    child: TelaStri(
                      conta: 'teste',
                      contexto: (_) async => const ContextoStri(),
                    ),
                  ),
                );
              },
              child: const Text('Abrir Stri'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir Stri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manual do Strider'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Passo a passo: Iniciar uma corrida'));
    await tester.pumpAndSettle();
    expect(find.textContaining('botão de corrida no centro'), findsOneWidget);
    expect(destino, isNull);
    await tester.tap(find.text('Iniciar uma corrida'));
    await tester.pumpAndSettle();
    expect(destino, DestinoStri.corrida);
    expect(find.text('Abrir Stri'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
