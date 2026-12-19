import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/l10n/texto_strider.dart';
import 'package:strider/planilhas/modelo_planilha.dart';
import 'package:strider/planilhas/agenda_planilha.dart';
import 'package:strider/planilhas/evolucao_planilha.dart';
import 'package:strider/telas/detalhes_corrida.dart';
import 'package:strider/telas/tela_amigos.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/ui/minha_conta.dart';
import 'package:strider/ui/metricas_corrida.dart';
import 'package:strider/ui/acoes_publicacao.dart';
import 'package:strider/ui/card_corrida.dart';
import 'package:strider/ui/feedback_strider.dart';
import 'package:strider/stri/tela_stri.dart';

void main() {
  setUpAll(() async {
    for (final family in ['PlusJakartaSans']) {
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
  });
  testWidgets('Minha conta distingue o Pro do acesso avulso à planilha', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    var abriu = false;
    for (final temPlanilhas in [false, true]) {
      await t.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  ConviteProStrider(
                    nome: ' Felipe Gouvea ',
                    temPlanilhas: temPlanilhas,
                    onAbrir: () => abriu = true,
                  ),
                  const Center(child: SeloProMinhaConta(plano: 'PRO 1')),
                ],
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.text('Planilhas Strider no PRO 2.'),
        temPlanilhas ? findsNothing : findsOneWidget,
      );
      expect(find.text('Felipe, seja Strider PRO'), findsOneWidget);
      expect(find.text('PRO'), findsOneWidget);
      expect(find.bySemanticsLabel('Plano PRO 1 ativo'), findsOneWidget);
      expect(t.takeException(), isNull);
    }
    await t.tap(find.text('Ver planos'));
    expect(abriu, isTrue);
  });

  final now = DateTime.now();
  final plan = PlanoTreino('revisao', ObjetivoPlanilha.cinco, [
    for (var i = 0; i < 7; i++)
      TreinoPlanilha(
        't$i',
        1,
        now.subtract(Duration(days: i)),
        'Corrida leve',
        [(nome: 'Corrida em ritmo leve', segundos: 45296, km: 123.45)],
        atividadeId: 'r$i',
        concluidas: 1,
        km: 123.45,
        segundos: 45296,
      ),
  ]);
  final cases = <String, Widget Function()>{
    'agenda': () => TelaAgendaPlanilha(
      plano: plan,
      dataInicial: now,
      abrir: (_) async {},
      reagendar: (_, _) async => false,
    ),
    'evolução': () => TelaEvolucaoPlanilha(
      plano: plan,
      dataInicial: now,
      abrir: (_) async {},
    ),
    'detalhes da atividade': () => const DetalhesCorrida({
      'km': 123.45,
      'seconds': 45296,
      'route': [],
      'atividade': {
        'title': 'Minha corrida com um título bastante comprido no Strider',
        'kcal': 12345,
        'splits': [],
        'pace_series': [],
        'media': [],
      },
    }),
    'seguidores numerosos': () => ContadoresRede(
      perfil: const {'followers': 12345678, 'following_count': 9876543},
      onAbrir: (_) {},
    ),
    'itens da conta': () => GrupoMinhaConta(
      titulo: 'MEUS ITENS',
      children: [
        const ItemMinhaConta(
          titulo: 'Meus tênis',
          icone: Icons.directions_run,
          emBreve: true,
        ),
        ItemMinhaConta(
          titulo: 'Estatísticas e evolução',
          icone: Icons.show_chart,
          onTap: () {},
        ),
        ItemMinhaConta(
          titulo: 'Histórico de corridas',
          icone: Icons.history,
          onTap: () {},
        ),
      ],
    ),
    'Stri': () => DicaStri(onAbrir: () {}, onDispensar: () {}, temSino: true),
    'convite Pro': () =>
        ConviteProStrider(nome: 'Felipe', temPlanilhas: false, onAbrir: () {}),
    'métricas extensas': () => const MetricasCorrida(
      distancia: '123.45',
      tempo: '12:34:56',
      ritmo: '12:34',
      kcal: '12345',
    ),
    'ações do feed': () => AcoesPublicacao(
      curtido: true,
      curtidas: '12345678',
      comentarios: '1234567',
      onCurtir: () {},
      onCurtidas: () {},
      onComentarios: () {},
      onCompartilhar: () {},
    ),
    'corrida do feed': () => CardCorrida(
      resumoNoFeed: true,
      post: {
        'id': 'r',
        'user_id': 'u',
        'name': 'Nome muito comprido de um corredor do aplicativo Strider',
        'avatar': '🏃',
        'frame': 'Padrao',
        'created_at': DateTime.now().toIso8601String(),
        'caption': 'Minha conquista de hoje',
        'km': 123.45,
        'seconds': 45296,
        'likes': 12345678,
        'liked': false,
        'comments': 1234567,
        'visibility': 'public',
        'route': const [],
        'atividade': const <String, dynamic>{},
      },
      onCurtir: (_) async => {},
      onComentarios: () {},
      onCompartilhar: () {},
    ),
    'conclusão da corrida': () => const TreinoConcluido(
      km: 123.45,
      tempo: '12:34:56',
      pace: '12:34 /km',
      kcal: '12345',
      motivacao:
          'Mais uma corrida concluída! Continue construindo sua história, um passo de cada vez.',
    ),
  };
  for (final locale in [
    const Locale('pt', 'BR'),
    const Locale('en', 'US'),
    const Locale('es'),
  ]) {
    for (final entry in cases.entries) {
      testWidgets(
        '${entry.key} em 320 px com texto ampliado — ${locale.languageCode}',
        (t) async {
          t.view.devicePixelRatio = 1;
          t.view.physicalSize = const Size(320, 760);
          addTearDown(t.view.resetDevicePixelRatio);
          addTearDown(t.view.resetPhysicalSize);
          await t.pumpWidget(
            MaterialApp(
              theme: StriderUI.theme,
              locale: locale,
              supportedLocales: const [
                Locale('pt', 'BR'),
                Locale('en', 'US'),
                Locale('es'),
              ],
              localizationsDelegates: const [
                IdiomaInterface.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.6)),
                child: child!,
              ),
              home:
                  const {
                    'agenda',
                    'evolução',
                    'detalhes da atividade',
                  }.contains(entry.key)
                  ? entry.value()
                  : Scaffold(
                      body: SingleChildScrollView(
                        padding: const EdgeInsets.all(22),
                        child: entry.value(),
                      ),
                    ),
            ),
          );
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        },
      );
    }
  }
}
