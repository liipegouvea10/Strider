import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strider/social/servico_push.dart';
import 'package:strider/l10n/texto_strider.dart';
import 'package:strider/ui/feedback_strider.dart';
import 'package:strider/ui/celebracao_trofeus.dart';
import 'package:strider/ui/arte_trofeu.dart';
import 'package:strider/ui/motivacao_corrida.dart';

void main() {
  testWidgets(
    'troféu brilha uma vez na celebração e respeita redução de movimento',
    (t) async {
      final acesso = t.platformDispatcher.accessibilityFeatures;
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: false);
      addTearDown(
        () => t.platformDispatcher.accessibilityFeaturesTestValue = acesso,
      );
      Future<void> mostrar(Widget arte, {bool semMovimento = false}) =>
          t.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(disableAnimations: semMovimento),
                child: Scaffold(body: Center(child: arte)),
              ),
            ),
          );

      const desbloqueado = ArteTrofeu(id: 'd1', altura: 77, conquistado: true);
      await mostrar(desbloqueado);
      expect(find.byType(ShaderMask), findsNothing);
      expect(find.byIcon(Icons.lock_outline), findsNothing);

      await mostrar(
        const ArteTrofeu(
          id: 'd2',
          altura: 77,
          conquistado: false,
          celebrar: true,
        ),
      );
      expect(find.byType(ShaderMask), findsNothing);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);

      const celebracao = ArteTrofeu(
        id: 'd1',
        altura: 100,
        conquistado: true,
        celebrar: true,
      );
      await mostrar(celebracao);
      await t.pump(const Duration(milliseconds: 350));
      expect(find.byType(ShaderMask), findsOneWidget);
      await t.pumpAndSettle();
      expect(find.byType(ShaderMask), findsNothing);
      await t.pump(const Duration(seconds: 2));
      expect(find.byType(ShaderMask), findsNothing);

      await mostrar(const SizedBox.shrink());
      await mostrar(celebracao, semMovimento: true);
      expect(find.byType(ShaderMask), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('motiva após salvar com a contagem local em três idiomas', (
    t,
  ) async {
    final segunda = DateTime(2026, 12, 14);
    final agora = DateTime(2026, 12, 14, 12);
    Map<String, dynamic> corrida(String id, DateTime data) => {
      'id': id,
      'data': data.toUtc().toIso8601String(),
    };
    final salva = corrida('salva', agora);
    final anterior = corrida(
      'domingo',
      segunda.subtract(const Duration(minutes: 1)),
    );
    final pedal = {
      ...corrida('pedal', segunda),
      'atividade': {'activity_type': 'cycle'},
    };
    final historico = [
      salva,
      anterior,
      pedal,
      for (var i = 1; i <= 27; i++)
        corrida('corrida-$i', segunda.add(Duration(minutes: i))),
    ];
    for (final (idioma, esperado) in [
      (const Locale('pt', 'BR'), 'Já são 28 corridas nesta semana.'),
      (const Locale('en', 'US'), 'That’s 28 runs this week.'),
      (const Locale('es'), 'Ya van 28 carreras esta semana.'),
    ]) {
      await t.pumpWidget(
        MaterialApp(
          locale: idioma,
          supportedLocales: const [
            Locale('pt', 'BR'),
            Locale('en', 'US'),
            Locale('es'),
          ],
          localizationsDelegates: const [
            IdiomaInterface.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Builder(
            builder: (context) {
              if (idioma.languageCode == 'pt') {
                expect(
                  mensagemMotivacaoCorrida(
                    context,
                    [salva, pedal],
                    'salva',
                    agora,
                  ),
                  startsWith('Sua primeira corrida no Strider.'),
                );
                expect(
                  mensagemMotivacaoCorrida(
                    context,
                    [
                      salva,
                      {...anterior, '_oculta': true},
                    ],
                    'salva',
                    agora,
                  ),
                  startsWith('Primeira corrida da semana'),
                );
                expect(
                  mensagemMotivacaoCorrida(context, [], 'salva', agora),
                  'Mais uma corrida concluída. Cada passo conta!',
                );
              }
              return TreinoConcluido(
                km: 3,
                tempo: '25:08',
                pace: '8:22/km',
                motivacao: mensagemMotivacaoCorrida(
                  context,
                  historico,
                  'salva',
                  agora,
                ),
              );
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining(esperado), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });

  Future<void> abrir(WidgetTester t, ValueChanged<bool?> result) async {
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result(
                  await showDialog<bool>(
                    context: context,
                    builder: (_) => const ContagemCorrida(),
                  ),
                );
              },
              child: const Text('Iniciar'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Iniciar'));
    await t.pump();
  }

  void verificarCamadas(WidgetTester t, String numero) {
    final camadas = find.text(numero);
    expect(camadas, findsNWidgets(3));
    final preenchimento = find.descendant(
      of: find.byType(ShaderMask),
      matching: camadas,
    );
    expect(preenchimento, findsOneWidget);
    final caixa = t.getRect(preenchimento);
    for (var i = 0; i < 3; i++) {
      expect(t.getRect(camadas.at(i)), caixa);
    }
  }

  testWidgets('Prepare-se cobre também as áreas do sistema', (t) async {
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(padding: const EdgeInsets.only(top: 44, bottom: 34)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<bool>(
                context: context,
                useSafeArea: false,
                builder: (_) => const ContagemCorrida(),
              ),
              child: const Text('Iniciar'),
            ),
          ),
        ),
      ),
    );
    final tela = t.getRect(find.byType(Scaffold));
    await t.tap(find.text('Iniciar'));
    await t.pumpAndSettle();
    expect(t.getRect(find.byType(Dialog)), tela);
    expect(t.widget<Dialog>(find.byType(Dialog)).backgroundColor?.a, 1);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
  });

  testWidgets('contagem só autoriza início depois de 3, 2, 1', (t) async {
    bool? result;
    await abrir(t, (value) => result = value);
    verificarCamadas(t, '3');
    await t.pump(const Duration(seconds: 1));
    verificarCamadas(t, '2');
    expect(result, isNull);
    await t.pump(const Duration(seconds: 1));
    verificarCamadas(t, '1');
    expect(result, isNull);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(result, isTrue);
    expect(find.text('Iniciar'), findsOneWidget);
  });

  testWidgets('alinha as camadas com texto ampliado durante o pulso', (
    t,
  ) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(boldText: true);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await abrir(t, (_) {});
    await t.pump(const Duration(milliseconds: 300));
    verificarCamadas(t, '3');
    await t.pump(const Duration(milliseconds: 700));
    await t.pump(const Duration(milliseconds: 90));
    verificarCamadas(t, '2');
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
  });

  testWidgets(
    'cancelar não inicia e não fecha a tela de GPS por um segundo pop',
    (t) async {
      bool? result;
      await abrir(t, (value) => result = value);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.text('Cancelar'));
      await t.pump(const Duration(seconds: 4));
      await t.pumpAndSettle();
      expect(result, isFalse);
      expect(find.text('Iniciar'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('sair do primeiro plano cancela a contagem', (t) async {
    addTearDown(
      () => t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    bool? result;
    await abrir(t, (value) => result = value);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump(const Duration(seconds: 4));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(result, isFalse);
    expect(find.text('Iniciar'), findsOneWidget);
  });

  testWidgets('feedback de toque anima sem repetir a ação e faz haptic', (
    t,
  ) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: false);
    addTearDown(
      () => t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true),
    );
    var calls = 0, haptics = 0;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics++;
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToqueStrider(
            onTap: () => calls++,
            child: const Padding(
              padding: EdgeInsets.all(30),
              child: Text('Card'),
            ),
          ),
        ),
      ),
    );
    final gesture = await t.startGesture(t.getCenter(find.text('Card')));
    await t.pump(const Duration(milliseconds: 150));
    expect(t.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, .98);
    await gesture.up();
    await t.pumpAndSettle();
    expect(calls, 1);
    expect(haptics, 1);
    expect(t.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1);
  });

  testWidgets('conclusão e sequência de troféus cabem com texto ampliado', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    for (final screen in [
      const TreinoConcluido(
        km: 3.42,
        tempo: '00:18:15',
        pace: '5:20/km',
        kcal: '428',
      ),
      const CelebracaoTrofeus(
        trofeus: [
          {
            'id': 'a',
            'title': 'Primeira Passada',
            'description': 'Sua primeira corrida.',
          },
          {
            'id': 'b',
            'title': 'Pé de Vento',
            'description': 'Corra pelo menos 3 km.',
          },
        ],
      ),
    ]) {
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: Scaffold(body: screen),
          ),
        ),
      );
      await t.pumpAndSettle();
      if (screen is TreinoConcluido) {
        expect(find.text('428 kcal'), findsOneWidget);
        expect(find.text('3,42 km'), findsOneWidget);
        expect(find.text('5:20 /km'), findsOneWidget);
      }
      if (screen is CelebracaoTrofeus) {
        await t.tap(find.text('Próximo'));
        await t.pumpAndSettle();
        expect(find.text('Pé de Vento'), findsOneWidget);
      }
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('celebração ocupa a tela e libera as métricas no fim', (t) async {
    final acesso = t.platformDispatcher.accessibilityFeatures;
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: false);
    addTearDown(
      () => t.platformDispatcher.accessibilityFeaturesTestValue = acesso,
    );
    const resumo = Scaffold(body: Text('3,42 km'));
    Widget tela({bool semMovimento = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: semMovimento),
        child: const CelebracaoConclusaoAtividade(resumo: resumo),
      ),
    );
    await t.pumpWidget(tela());
    await t.pump(const Duration(milliseconds: 900));
    expect(find.text('Mandou bem!').hitTestable(), findsOneWidget);
    expect(find.text('3,42 km'), findsNothing);
    final pintura = find.descendant(
      of: find.byType(CelebracaoConclusaoAtividade),
      matching: find.byType(CustomPaint),
    );
    expect(t.getSize(pintura.first), t.getSize(find.byType(Scaffold)));
    await t.pumpAndSettle();
    expect(find.text('Mandou bem!'), findsNothing);
    expect(find.text('3,42 km'), findsOneWidget);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(tela());
    await t.tap(find.byTooltip('Pular animação'));
    await t.pump();
    expect(find.text('3,42 km'), findsOneWidget);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(tela(semMovimento: true));
    expect(find.text('3,42 km'), findsOneWidget);
    expect(find.text('Mandou bem!'), findsNothing);
  });

  testWidgets('aviso da atividade respeita a preferência do aparelho', (
    t,
  ) async {
    const canal = MethodChannel('strider/social_push');
    final chamadas = <MethodCall>[];
    final mensageiro = t.binding.defaultBinaryMessenger;
    mensageiro.setMockMethodCallHandler(canal, (chamada) async {
      chamadas.add(chamada);
      return null;
    });
    addTearDown(() => mensageiro.setMockMethodCallHandler(canal, null));
    SharedPreferences.setMockInitialValues({'strider_push_ativado': false});
    Future<void> avisar() => ServicoPush.notificarAtividadeSalva(
      id: 'atividade-teste',
      titulo: 'Mandou bem!',
      corpo: 'Atividade salva · 3,42 km · 18:15',
    );
    await avisar();
    expect(chamadas, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('strider_push_ativado', true);
    await avisar();
    expect(chamadas.single.method, 'workoutSaved');
    expect(chamadas.single.arguments, {
      'id': 'atividade-teste',
      'title': 'Mandou bem!',
      'body': 'Atividade salva · 3,42 km · 18:15',
    });
  });
}
