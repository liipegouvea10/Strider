import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/modelos/modalidade_atividade.dart';
import 'package:strider/telas/tela_salvar_atividade.dart';

void main() {
  testWidgets('só compartilha mapa real quando selecionado para o Feed', (
    t,
  ) async {
    Map<String, dynamic>? salvo;
    for (final privado in [false, true]) {
      await t.pumpWidget(
        MaterialApp(
          home: TelaSalvarAtividade(
            key: ValueKey(privado),
            rota: const [
              {'lat': -22.9, 'lng': -43.1},
              {'lat': -22.9, 'lng': -43.11},
              {'lat': -22.9, 'lng': -43.12},
              {'lat': -22.9, 'lng': -43.13},
            ],
            km: 3,
            segundos: 900,
            salvar: (valor) async => salvo = valor,
          ),
        ),
      );
      await t.pumpAndSettle();
      final mapa = find.widgetWithText(ChoiceChip, 'Mapa real');
      final tracado = find.widgetWithText(ChoiceChip, 'Só traçado');
      await t.ensureVisible(mapa);
      expect(t.widget<ChoiceChip>(tracado).selected, isTrue);
      await t.tap(mapa);
      await t.pumpAndSettle();
      expect(t.widget<ChoiceChip>(mapa).selected, isTrue);
      if (privado) {
        final visibilidade = find.byTooltip('Visibilidade da atividade');
        await t.ensureVisible(visibilidade);
        await t.tap(visibilidade);
        await t.pumpAndSettle();
        await t.tap(find.text('Somente eu'));
        await t.pumpAndSettle();
        expect(mapa, findsNothing);
      }
      await t.tap(find.widgetWithText(FilledButton, 'Salvar Atividade'));
      await t.pump();
      expect(salvo?['share_map'], privado ? isNull : isTrue);
    }
  });

  testWidgets('pedalada exibe velocidade baseada no tempo em movimento', (
    t,
  ) async {
    Map<String, dynamic>? salvo;
    await t.pumpWidget(
      MaterialApp(
        home: TelaSalvarAtividade(
          rota: const [],
          modalidade: ModalidadeAtividade.ciclismo,
          km: 5,
          segundos: 1800,
          segundosMovimento: 900,
          salvar: (dados) async => salvo = dados,
        ),
      ),
    );
    expect(find.text('20.0 km/h'), findsOneWidget);
    expect(find.text('Velocidade média'), findsOneWidget);
    final salvar = find.widgetWithText(FilledButton, 'Salvar Atividade');
    await t.ensureVisible(salvar);
    await t.tap(salvar);
    await t.pump();
    expect(salvo?['activity_type'], 'cycle');
  });

  testWidgets('descartar exige confirmação e não chama salvamento', (t) async {
    var saves = 0, discards = 0;
    await t.pumpWidget(
      MaterialApp(
        home: TelaSalvarAtividade(
          rota: const [],
          km: 3,
          segundos: 900,
          salvar: (_) async {
            saves++;
          },
          descartar: () async {
            discards++;
          },
        ),
      ),
    );
    await t.tap(find.text('Descartar Atividade'));
    await t.pumpAndSettle();
    expect(discards, 0);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(discards, 0);
    await t.tap(find.text('Descartar Atividade'));
    await t.pumpAndSettle();
    await t.tap(find.text('Descartar'));
    await t.pumpAndSettle();
    expect(discards, 1);
    expect(saves, 0);
  });
  testWidgets(
    'tela pequena com texto ampliado mantém ações e título acessíveis',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(
              ctx,
            ).copyWith(textScaler: const TextScaler.linear(1.8)),
            child: child!,
          ),
          home: TelaSalvarAtividade(
            rota: const [],
            km: 42.195,
            segundos: 14400,
            salvar: (_) async {},
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('Salvar Atividade'), findsOneWidget);
      expect(find.text('Descartar Atividade'), findsOneWidget);
      await t.tap(find.byType(TextField));
      await t.pump();
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'layout compacto salva título e métricas com feed público por padrão',
    (tester) async {
      tester.view.physicalSize = const Size(430, 2100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Map<String, dynamic>? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: TelaSalvarAtividade(
            rota: const [],
            km: 5,
            segundos: 1500,
            salvar: (d) async {
              saved = d;
            },
          ),
        ),
      );
      await tester.enterText(find.byType(TextField).at(0), 'Treino épico');
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Notas privadas'), findsNothing);
      expect(find.text('DISTÂNCIA'), findsOneWidget);
      expect(find.text('PACE MÉDIO'), findsOneWidget);
      expect(find.text('TEMPO TOTAL'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar Atividade'));
      await tester.pump();
      expect(saved?['title'], 'Treino épico');
      expect(saved?['private_notes'], '');
      expect(saved?['effort'], 'Moderado');
      expect(saved?['visibility'], 'public');
      expect(saved?['muted'], false);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('tela estreita permite retomar e não salva automaticamente', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => Navigator.push(
              ctx,
              MaterialPageRoute<void>(
                builder: (_) => TelaSalvarAtividade(
                  rota: const [],
                  km: 1,
                  segundos: 400,
                  salvar: (_) async {
                    calls++;
                  },
                ),
              ),
            ),
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Voltar para a corrida'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.text('Abrir'), findsOneWidget);
  });
  testWidgets(
    'usuário pode trocar o feed público por Somente eu antes de salvar',
    (t) async {
      t.view.physicalSize = const Size(430, 1500);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      Map<String, dynamic>? saved;
      await t.pumpWidget(
        MaterialApp(
          home: TelaSalvarAtividade(
            rota: const [],
            km: 3,
            segundos: 900,
            salvar: (value) async => saved = value,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Para todos (Feed)'), findsOneWidget);
      await t.tap(find.byTooltip('Visibilidade da atividade'));
      await t.pumpAndSettle();
      await t.tap(find.text('Somente eu'));
      await t.pumpAndSettle();
      await t.tap(find.text('Salvar Atividade'));
      await t.pumpAndSettle();
      expect(saved?['visibility'], 'private');
      expect(saved?['muted'], true);
    },
  );
}
