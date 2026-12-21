import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/planilhas/servico_planilhas.dart';
import 'package:strider/planilhas/ajuste_planilha.dart';
import 'package:strider/planilhas/agenda_planilha.dart';
import 'package:strider/planilhas/evolucao_planilha.dart';
import 'package:strider/l10n/texto_strider.dart';
import 'package:strider/planilhas/componentes_planilha.dart';
import 'package:strider/planilhas/tela_planilhas.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/convites_strider.dart';
import 'package:strider/planilhas/modelo_planilha.dart';

const id = '8ad71c03-7af1-4b40-b17f-4fc4fb074c43';

class _PlanilhaFixture extends ServicoPlanilhas {
  _PlanilhaFixture(this.plano, {this.encerrada}) : super('runner');
  final PlanoTreino plano;
  final PlanoTreino? encerrada;
  int gravacoes = 0;
  bool falharAoSalvar = false, sincronizado = true;

  @override
  Future<bool> salvar(PlanoTreino plano) async {
    if (falharAoSalvar) throw StateError('Falha ao gravar neste aparelho');
    gravacoes++;
    return sincronizado;
  }

  @override
  Future<bool?> verificarAcesso() async => acesso;
  bool? acesso = true;

  @override
  Future<List<PlanoTreino>> listar({bool apenasLocal = false}) async => [
    plano,
    if (encerrada != null) encerrada!,
  ];
}

TreinoPlanilha _corrida(String id, DateTime data) =>
    TreinoPlanilha(id, 1, data, 'Corrida leve', [
      (nome: 'Aquecimento', segundos: 300, km: 0),
      (nome: 'Corrida em ritmo leve', segundos: 1500, km: 0),
      (nome: 'Volta à calma', segundos: 300, km: 0),
    ]);

void main() {
  testWidgets('consulta indisponível permite tentar sem exibir oferta', (
    t,
  ) async {
    final fixture = _PlanilhaFixture(
      PlanoTreino(id, ObjetivoPlanilha.cinco, [
        _corrida('sessao', DateTime.now()),
      ]),
    )..acesso = null;
    await t.pumpWidget(
      MaterialApp(
        home: TelaPlanilhas(
          conta: 'runner',
          servico: fixture,
          iniciar: (_, __) async {},
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Acesso à planilha indisponível'), findsOneWidget);
    fixture.acesso = true;
    await t.tap(find.text('Tentar novamente'));
    await t.pumpAndSettle();
    expect(find.text('Minha planilha'), findsOneWidget);
  });

  testWidgets('atalhos e filtro da planilha funcionam com texto ampliado', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 760);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    final agora = DateTime.now();
    final feito = _corrida('feito', agora)
      ..atividadeId = 'run'
      ..concluidas = 3;
    final agendado = _corrida('agendado', agora)..tipo = 'Fartlek';
    final fixture = _PlanilhaFixture(
      PlanoTreino(id, ObjetivoPlanilha.cinco, [feito, agendado]),
      encerrada: PlanoTreino('arquivada', ObjetivoPlanilha.dez, [
        feito,
      ], encerrado: true),
    );
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.6)),
          child: child!,
        ),
        home: TelaPlanilhas(
          conta: 'runner',
          servico: fixture,
          iniciar: (_, _) async {},
        ),
      ),
    );
    await t.pumpAndSettle();
    final agenda = find.widgetWithText(ListTile, 'Agenda');
    final progresso = find.widgetWithText(ListTile, 'Progresso');
    await t.ensureVisible(agenda);
    await t.tap(agenda);
    await t.pumpAndSettle();
    expect(find.byType(TelaAgendaPlanilha), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.ensureVisible(progresso);
    await t.tap(progresso);
    await t.pumpAndSettle();
    expect(find.byType(TelaEvolucaoPlanilha), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();

    final filtrar = find.widgetWithText(TextButton, 'Filtrar');
    await t.scrollUntilVisible(filtrar, 140);
    await t.tap(filtrar);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ListTile, 'Concluído').last);
    await t.pumpAndSettle();
    final aplicar = find.widgetWithText(FilledButton, 'Aplicar filtros');
    await t.ensureVisible(aplicar);
    await t.tap(aplicar);
    await t.pumpAndSettle();
    final limpar = find.widgetWithText(TextButton, 'Limpar filtro');
    expect(limpar, findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Fartlek'), findsNothing);
    await t.ensureVisible(limpar);
    await t.tap(limpar);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.widgetWithText(ListTile, 'Fartlek'),
      120,
      maxScrolls: 12,
    );
    expect(find.widgetWithText(ListTile, 'Fartlek'), findsOneWidget);

    final historico = find.widgetWithText(ListTile, 'Histórico');
    await t.scrollUntilVisible(historico, -140);
    await t.pumpAndSettle();
    await t.tap(historico);
    await t.pumpAndSettle();
    await t.tap(find.text('Primeiros 10 km'));
    await t.pumpAndSettle();
    expect(find.text('Primeiros 10 km'), findsOneWidget);
    expect(find.text('Voltar para planilha ativa'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('avisos mostram a permissão e só mudam depois de salvar', (
    t,
  ) async {
    final plano = PlanoTreino(id, ObjetivoPlanilha.cinco, [
      _corrida('novo', DateTime.now()),
    ], lembretes: false);
    final fixture = _PlanilhaFixture(plano)..falharAoSalvar = true;
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaPlanilhas(
          conta: 'runner',
          servico: fixture,
          iniciar: (_, _) async {},
        ),
      ),
    );
    await t.pumpAndSettle();
    final avisos = find.widgetWithText(ListTile, 'Avisos');
    await t.ensureVisible(avisos);
    await t.tap(avisos);
    await t.pumpAndSettle();
    expect(find.text('Configurar avisos no celular'), findsOneWidget);
    expect(find.text('Receber notificações no celular'), findsOneWidget);
    final lembretes = find.widgetWithText(
      SwitchListTile,
      'Lembretes dos treinos',
    );
    await t.tap(lembretes);
    await t.pumpAndSettle();
    expect(t.widget<SwitchListTile>(lembretes).value, isFalse);
    expect(plano.lembretes, isFalse);
    expect(
      find.text('Não foi possível salvar os lembretes. Tente novamente.'),
      findsOneWidget,
    );

    fixture.falharAoSalvar = false;
    fixture.sincronizado = false;
    await t.tap(lembretes);
    await t.pumpAndSettle();
    expect(t.widget<SwitchListTile>(lembretes).value, isTrue);
    expect(plano.lembretes, isTrue);
    expect(
      find.text(
        'Salvo neste aparelho. Os lembretes serão atualizados ao sincronizar.',
      ),
      findsOneWidget,
    );
    expect(fixture.gravacoes, 1);
  });

  testWidgets('agenda localizada cabe em 320 px em inglês e espanhol', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 760);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    final inicial = DateTime(2026, 12, 7);
    final plano = PlanoTreino(id, ObjetivoPlanilha.cinco, [
      _corrida('feito', inicial),
    ]);
    for (final (locale, agenda, mes) in [
      (const Locale('en', 'US'), 'Schedule', 'Month'),
      (const Locale('es'), 'Agenda', 'Mes'),
    ]) {
      await t.pumpWidget(
        MaterialApp(
          key: ValueKey(locale),
          supportedLocales: [locale],
          locale: locale,
          localizationsDelegates: const [
            IdiomaInterface.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          theme: StriderUI.theme,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
            child: TelaAgendaPlanilha(
              plano: plano,
              dataInicial: inicial,
              abrir: (_) async {},
              reagendar: (_, _) async => false,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(agenda, findRichText: true), findsOneWidget);
      await t.tap(find.text(mes, findRichText: true));
      await t.pumpAndSettle();
      expect(find.text('31'), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });

  test(
    'calendário identifica treino previsto, conclusão, falta e descanso',
    () {
      final hoje = DateTime(2026, 12, 13);
      final feito = _corrida('feito', DateTime(2026, 12, 7))
        ..atividadeId = 'atividade'
        ..concluidas = 3;
      final parcial = _corrida('parcial', DateTime(2026, 12, 8))
        ..atividadeId = 'parcial'
        ..concluidas = 1;
      final futuro = _corrida('futuro', DateTime(2026, 12, 14));
      final falta = _corrida('falta', DateTime(2026, 12, 10));
      expect(marcasDoDia([feito], hoje, dentro: true), [MarcaAgenda.concluido]);
      expect(marcasDoDia([falta], hoje, dentro: true), [MarcaAgenda.falta]);
      expect(marcasDoDia([parcial, futuro], hoje, dentro: true), [
        MarcaAgenda.parcial,
        MarcaAgenda.treino,
      ]);
      final treinoHoje = _corrida('hoje', hoje);
      expect(marcasDoDia([treinoHoje], hoje, dentro: true), [
        MarcaAgenda.treino,
      ]);
      expect(
        marcasDoDia(
          [treinoHoje],
          hoje.add(const Duration(days: 1)),
          dentro: true,
        ),
        [MarcaAgenda.falta],
      );
      treinoHoje
        ..atividadeId = 'salva'
        ..concluidas = 3;
      expect(marcasDoDia([treinoHoje], hoje, dentro: true), [
        MarcaAgenda.concluido,
      ]);
      expect(marcasDoDia([], hoje, dentro: true), [MarcaAgenda.descanso]);
      expect(marcasDoDia([], hoje, dentro: false), isEmpty);
    },
  );

  testWidgets('agenda mensal seleciona a data e abre a sessão exata', (
    t,
  ) async {
    final feita = _corrida('feito', DateTime(2026, 12, 7))
      ..atividadeId = 'corrida'
      ..concluidas = 3
      ..km = 4
      ..segundos = 1920;
    final futuro = _corrida('outro', DateTime(2026, 12, 9))..tipo = 'Fartlek';
    final plano = PlanoTreino(id, ObjetivoPlanilha.cinco, [feita, futuro]);
    final abertos = <String>[];
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaAgendaPlanilha(
          plano: plano,
          dataInicial: feita.data,
          abrir: (treino) async => abertos.add(treino.id),
          reagendar: (_, _) async => false,
        ),
      ),
    );
    await t.tap(find.text('9'));
    await t.pumpAndSettle();
    expect(find.text('Fartlek'), findsOneWidget);
    expect(abertos, isEmpty);
    await t.tap(find.text('Mês'));
    await t.pumpAndSettle();
    await t.tap(find.text('9'));
    await t.pumpAndSettle();
    final ficha = find.text('Fartlek');
    await t.scrollUntilVisible(ficha, 100);
    await t.pumpAndSettle();
    await t.ensureVisible(ficha);
    await t.pumpAndSettle();
    await t.tap(ficha);
    await t.pumpAndSettle();
    expect(abertos, ['outro']);
    expect(t.takeException(), isNull);
  });

  testWidgets('evolução exibe a conclusão e seleciona o ritmo pelo gráfico', (
    t,
  ) async {
    final semana = inicioSemanaPlanilha(DateTime.now());
    final primeira = _corrida('primeira', semana)
      ..atividadeId = 'a'
      ..concluidas = 3
      ..km = 4
      ..segundos = 1920;
    final segunda = _corrida('segunda', semana.add(const Duration(hours: 12)))
      ..atividadeId = 'b'
      ..concluidas = 3
      ..km = 5
      ..segundos = 2100;
    final maisTarde = _corrida(
      'futuro',
      DateTime.now().add(const Duration(days: 9)),
    );
    final plano = PlanoTreino(id, ObjetivoPlanilha.cinco, [
      primeira,
      segunda,
      maisTarde,
    ]);
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaEvolucaoPlanilha(
          plano: plano,
          dataInicial: semana,
          abrir: (_) async {},
        ),
      ),
    );
    await t.tap(find.text('Desde o início'));
    await t.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('2 de 2'), findsOneWidget);
    final grafico = find.byKey(const ValueKey('grafico-ritmo-planilha'));
    await t.scrollUntilVisible(grafico, 150);
    expect(find.textContaining('· 7:00 /km'), findsOneWidget);
    await t.tapAt(t.getTopLeft(grafico) + const Offset(14, 50));
    await t.pumpAndSettle();
    expect(find.textContaining('· 8:00 /km'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('horários exibem somente o período ativo, em 24 horas', (
    tester,
  ) async {
    TimeOfDay? resultado;
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                resultado = await escolherHoraPlanilha(
                  context,
                  const TimeOfDay(hour: 7, minute: 30),
                );
              },
              child: const Text('Escolher'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Escolher'));
    await tester.pumpAndSettle();
    expect(find.text('07:30'), findsOneWidget);
    expect(find.text('12:00'), findsNothing);
    await tester.tap(find.text('Tarde'));
    await tester.pumpAndSettle();
    expect(find.text('07:30'), findsNothing);
    expect(find.text('12:00'), findsOneWidget);
    await tester.tap(find.text('12:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar horário'));
    await tester.pumpAndSettle();
    expect(resultado, const TimeOfDay(hour: 12, minute: 0));
  });

  testWidgets(
    'calendário de data usa pt-BR mesmo quando o app está em inglês',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en', 'US'),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => escolherDataPlanilha(
                  context,
                  initialDate: DateTime(2026, 12, 8),
                  firstDate: DateTime(2026, 12, 1),
                  lastDate: DateTime(2026, 12, 20),
                ),
                child: const Text('Calendário'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Calendário'));
      await tester.pumpAndSettle();
      expect(find.textContaining('dezembro', findRichText: true), findsWidgets);
      expect(find.text('Cancel'), findsNothing);
    },
  );

  testWidgets('feedback pesado é salvo e ajuste exige confirmação', (
    tester,
  ) async {
    final agora = DateTime.now();
    final feita = _corrida('feita', agora)
      ..atividadeId = 'run'
      ..concluidas = 3
      ..segundos = 2100
      ..km = 4.5;
    final proxima = _corrida('seguinte', agora.add(const Duration(days: 2)));
    final fixture = _PlanilhaFixture(
      PlanoTreino(id, ObjetivoPlanilha.cinco, [feita, proxima]),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: TelaPlanilhas(
          conta: 'runner',
          sessao: feita.id,
          servico: fixture,
          iniciar: (_, _) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Treino concluído'), findsOneWidget);
    expect(find.text('Ver atividade completa'), findsOneWidget);
    await tester.ensureVisible(find.text('Pesado'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesado'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Salvar feedback'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar feedback'));
    await tester.pumpAndSettle();
    expect(feita.esforco, 'Pesado');
    await tester.ensureVisible(find.text('Ver ajuste sugerido'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver ajuste sugerido'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Antes ·'), findsOneWidget);
    expect(find.textContaining('Depois ·'), findsOneWidget);
    expect(proxima.tipo, 'Corrida leve');
    await tester.tap(find.text('Aplicar ajuste'));
    await tester.pumpAndSettle();
    expect(proxima.tipo, 'Recuperação leve');
    expect(fixture.gravacoes, 2);
    expect(feita.concluido, isTrue);
  });

  test(
    'retomada preserva datas e histórico; falta de tempo não reduz carga',
    () {
      final agora = DateTime(2026, 12, 7, 9);
      final tempos = [
        _corrida('antiga-1', DateTime(2026, 12, 2)),
        _corrida('antiga-2', DateTime(2026, 12, 4)),
        _corrida('proxima', DateTime(2026, 12, 8)),
        _corrida('proxima-2', DateTime(2026, 12, 10)),
        _corrida('outra-semana', DateTime(2026, 12, 15)),
      ];
      final plano = PlanoTreino(id, ObjetivoPlanilha.cinco, tempos);
      final origem = tempos.first
        ..motivo = MotivoTreino.tempo.name
        ..esforco = 'Pesado';
      expect(proporAjustes(plano, agora, origem: origem), isEmpty);
      final propostas = proporAjustes(plano, agora, retomada: true);
      expect(propostas.map((a) => a.treino.id), ['proxima', 'proxima-2']);
      final antes = tempos.map((t) => t.data).toList();
      for (final proposta in propostas) {
        expect(proposta.podeAplicar(plano, agora), isTrue);
        expect(proposta.segundos, lessThan(proposta.treino.segundosPrevistos));
        proposta.aplicar();
      }
      expect(tempos.map((t) => t.data).toList(), antes);
      expect(tempos.first.tipo, 'Corrida leve');
      expect(proporAjustes(plano, agora, retomada: true), isEmpty);
    },
  );

  testWidgets(
    'planilha e sessão exata cabem em tela estreita com texto ampliado',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final data = DateTime.now().add(const Duration(days: 1));
      final sessao = TreinoPlanilha(id, 1, data, 'Corrida e caminhada', [
        (nome: 'Aquecimento', segundos: 300, km: 0.0),
        (nome: 'Ritmo leve', segundos: 900, km: 0.0),
        (nome: 'Volta à calma', segundos: 300, km: 0.0),
      ]);
      final plano = PlanoTreino(id, ObjetivoPlanilha.cinco, [sessao]);
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.45)),
            child: TelaPlanilhas(
              conta: 'runner',
              sessao: sessao.id,
              servico: _PlanilhaFixture(plano),
              iniciar: (_, _) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Treino da planilha'), findsOneWidget);
      expect(find.text('Aquecimento'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Minha planilha'), findsOneWidget);
      expect(find.text('Ver treino'), findsOneWidget);
      expect(find.text('RITMO MÉDIO'), findsNothing);
      final progresso = find.widgetWithText(ListTile, 'Progresso');
      await tester.scrollUntilVisible(progresso, 200);
      await tester.tap(progresso);
      await tester.pumpAndSettle();
      expect(find.text('Evolução'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Ritmo médio'), 150);
      expect(find.text('Ritmo médio'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test('meta mensal é distribuída e cada sessão mantém um id estável', () {
    final plano = montarPlanilha(
      id: id,
      objetivo: ObjetivoPlanilha.mensal,
      dias: {2, 4, 7},
      inicio: DateTime(2026, 12, 6, 22),
      hora: 7,
      minuto: 30,
      kmSemana: 18,
      minutosConfortaveis: 30,
      metaMensal: 48,
    );
    expect(plano.treinos.length, 12);
    expect(plano.treinos.map((t) => t.id).toSet().length, 12);
    expect(plano.treinos.fold<double>(0, (sum, t) => sum + t.kmPrevistos), 48);
    expect(PlanoTreino.fromMap(plano.toMap()).toMap(), plano.toMap());
  });

  test('treino guiado preserva a etapa e os marcos de tempo na retomada', () {
    final treino = TreinoPlanilha(id, 1, DateTime(2026, 12, 8), 'Teste', [
      (nome: 'Aquecimento', segundos: 120, km: 0),
      (nome: 'Corrida leve', segundos: 0, km: 1),
      (nome: 'Recuperação', segundos: 60, km: 0),
    ]);
    final guia = AcompanhamentoPlanilha(treino);
    expect(guia.atualizar(119, 0.1), isFalse);
    expect(guia.atualizar(120, 0.2), isTrue);
    final recuperado = AcompanhamentoPlanilha.restaurar(guia.checkpoint());
    expect(recuperado.atualizar(240, 1.19), isFalse);
    expect(recuperado.atualizar(241, 1.2), isTrue);
    expect(recuperado.atualizar(301, 1.2), isTrue);
    expect(recuperado.etapa, isNull);
    expect(recuperado.atualizar(302, 2), isFalse);
  });

  test('lembrete abre a sessão exata e recusa identificador inválido', () {
    ConvitesStrider.pendente.value = null;
    ConvitesStrider.receber(Uri.parse('strider://training/invalido'));
    expect(ConvitesStrider.pendente.value, isNull);
    ConvitesStrider.receber(Uri.parse('strider://training/$id'));
    expect(ConvitesStrider.pendente.value?.pathSegments.single, id);
    ConvitesStrider.pendente.value = null;
  });
}
