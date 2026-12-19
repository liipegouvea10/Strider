import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/telas/detalhes_semana.dart';
import 'package:strider/ui/grafico_evolucao_corridas.dart';
import 'package:strider/ui/strider_ui.dart';

Map<String, dynamic> _corrida(
  DateTime data,
  double km,
  int segundos,
  String nome,
) => {
  'data': data.toIso8601String(),
  'distanciaKm': km,
  'segundosTotais': segundos,
  'atividade': {'title': nome},
};

void main() {
  test(
    'mês usa todos os dias e ritmo ignora registros sem tempo ou distância',
    () {
      final inicio = DateTime(2026, 12, 1);
      final fim = DateTime(2027, 1, 1);
      final faixas = agruparEvolucao(
        [
          _corrida(inicio, 2, 600, 'A'),
          _corrida(DateTime(2026, 12, 7), 6, 2400, 'B'),
          _corrida(DateTime(2026, 12, 7), 2, 0, 'Sem tempo'),
          _corrida(DateTime(2026, 12, 8), 0, 450, 'Sem distância'),
          _corrida(DateTime(2026, 12, 31), 4, 1200, 'Última'),
          _corrida(fim, 1, 300, 'Outro mês'),
        ],
        inicio: inicio,
        fim: fim,
        mensal: true,
      );
      expect(faixas.map((f) => f.inicio.day), [1, 8, 15, 22, 29]);
      expect(faixas.last.fim, fim);
      expect(faixas.first.valor(MetricaEvolucao.ritmo), 375);
      expect(faixas[1].valor(MetricaEvolucao.ritmo), isNull);
      expect(faixas[2].valor(MetricaEvolucao.ritmo), isNull);
      expect(faixas.last.valor(MetricaEvolucao.distancia), 4);
      expect(faixas.first.valor(MetricaEvolucao.corridas), 3);
    },
  );

  testWidgets('trocar métrica mantém seleção, limpar restaura a lista', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    final agora = DateTime.now();
    final corridas = [
      _corrida(
        DateTime(agora.year, agora.month, 9),
        5,
        1500,
        'Corrida da segunda faixa',
      ),
      _corrida(
        DateTime(agora.year, agora.month, 3),
        2,
        700,
        'Corrida da primeira faixa',
      ),
    ];
    await t.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: DetalhesSemana(corridas: corridas),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Mês'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('8–14'), 220);
    await t.tap(find.text('8–14'));
    await t.pumpAndSettle();
    final grafico = find.byType(GraficoEvolucaoCorridas);
    expect(t.widget<GraficoEvolucaoCorridas>(grafico).selecao, 1);
    await t.ensureVisible(find.widgetWithText(ChoiceChip, 'Ritmo'));
    await t.tap(find.widgetWithText(ChoiceChip, 'Ritmo'));
    await t.pumpAndSettle();
    expect(
      t.widget<GraficoEvolucaoCorridas>(grafico).metrica,
      MetricaEvolucao.ritmo,
    );
    expect(t.widget<GraficoEvolucaoCorridas>(grafico).selecao, 1);
    await t.scrollUntilVisible(find.text('Corrida da segunda faixa'), 200);
    expect(find.text('Corrida da primeira faixa'), findsNothing);
    await t.ensureVisible(find.byTooltip('Limpar seleção'));
    await t.tap(find.byTooltip('Limpar seleção'));
    await t.pumpAndSettle();
    expect(t.widget<GraficoEvolucaoCorridas>(grafico).selecao, isNull);
    await t.scrollUntilVisible(find.text('Corrida da primeira faixa'), 200);
    expect(t.takeException(), isNull);
  });
}
