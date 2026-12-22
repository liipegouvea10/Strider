import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/modelos/recordes_pessoais.dart';
import 'package:strider/ui/feedback_strider.dart';

List<Map<String, double>> rota(List<(int, int)> pontos, {int? quebra}) => [
  for (final (indice, (metros, segundos)) in pontos.indexed)
    {
      'lat': 0,
      'lng': metros / 111194.93,
      't_ms': segundos * 1000.0,
      if (indice == quebra) 'segment_start': 1,
    },
];

void main() {
  test('procura o melhor trecho contínuo com início fracionário', () {
    final pontos = [
      for (var i = 0; i <= 10; i++) (i * 60, i * 12),
      for (var i = 1; i <= 8; i++) (600 + i * 60, 120 + i * 24),
    ];
    final marcas = melhoresEsforcos(rota(pontos));
    final rp = marcas.first;
    expect(rp.metros, 400);
    expect(rp.ms, closeTo(80000, 100));
    expect(rp.fim - rp.inicio, closeTo(400 / 60, 0.01));
  });

  test('não cruza uma interrupção nem inventa horário de rota antiga', () {
    final pontos = [for (var i = 0; i <= 10; i++) (i * 60, i * 12)];
    expect(melhoresEsforcos(rota(pontos, quebra: 5)), isEmpty);
    final antiga = rota(pontos).map((p) => p..remove('t_ms')).toList();
    expect(melhoresEsforcos(antiga), isEmpty);
  });

  test('primeira marca e empate não disparam RP', () {
    Map<String, dynamic> atividade(String id, String data, int ms) => {
      'id': id,
      'data': data,
      'atividade': {
        'best_efforts': [EsforcoRp(1000, ms, 0, 10).toMap()],
      },
    };
    final historico = [
      atividade('primeira', '2026-12-19T12:00:00Z', 360000),
      atividade('empate', '2026-12-20T12:00:00Z', 360000),
      atividade('maisRapida', '2026-12-21T12:00:00Z', 300000),
    ];
    expect(recordesDaAtividade(historico, 'primeira'), isEmpty);
    expect(recordesDaAtividade(historico, 'empate'), isEmpty);
    final rp = recordesDaAtividade(historico, 'maisRapida').single;
    expect(rp.anteriorMs, 360000);
    expect(tempoRp(rp.marca.ms), '5:00');
  });

  testWidgets('conclusão mostra distância e tempo do novo recorde', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TreinoConcluido(
            km: 1,
            tempo: '5:00',
            pace: '5:00/km',
            recordes: [
              (marca: EsforcoRp(1000, 300000, 0, 10), anteriorMs: 360000),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Novo recorde pessoal'), findsOneWidget);
    expect(find.text('1 km · 5:00'), findsOneWidget);
  });
}
