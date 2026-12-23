import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strider/servico_feed.dart';
import 'package:strider/social/servico_contadores_abas.dart';
import 'package:strider/ui/barra_abas_com_contadores.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _ContadoresFake implements ServicoContadoresAbas {
  final eventos = StreamController<AbaSocial?>.broadcast();
  final itens = <AbaSocial, List<MarcaAba>>{};

  @override
  DateTime? get inicioConta => null;

  void adicionar(AbaSocial aba, String id) {
    (itens[aba] ??= []).add((data: DateTime.utc(2026, 12, 1), id: id));
    eventos.add(aba);
  }

  @override
  Stream<AbaSocial?> observar() => eventos.stream;

  @override
  Future<NovidadesAba> consultar(AbaSocial aba, MarcaAba? vista) async {
    final novas = (itens[aba] ?? []).where(
      (item) => vista == null || item.id.compareTo(vista.id) > 0,
    );
    return (total: novas.length, ultima: novas.lastOrNull);
  }
}

class _RedeHttp implements ServicoFeed {
  _RedeHttp(this.client);

  @override
  final SupabaseClient client;

  @override
  String get owner => 'usuario';

  @override
  void conferir() {}

  @override
  dynamic noSuchMethod(Invocation chamada) => super.noSuchMethod(chamada);
}

void main() {
  testWidgets('abas zeram separadamente e lembram a leitura ao reabrir', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final s = _ContadoresFake()
      ..adicionar(AbaSocial.feed, '01')
      ..adicionar(AbaSocial.feed, '02')
      ..adicionar(AbaSocial.duelos, '01')
      ..adicionar(AbaSocial.clas, '01')
      ..adicionar(AbaSocial.clas, '02')
      ..adicionar(AbaSocial.clas, '03');
    addTearDown(s.eventos.close);

    final clasAbertos = ValueNotifier(false);
    addTearDown(clasAbertos.dispose);

    Widget app(String conta) {
      var indice = 3;
      return MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: Text('Aba $indice'),
            bottomNavigationBar: BarraAbasComContadores(
              key: ValueKey(conta),
              conta: conta,
              servico: s,
              clasAbertos: clasAbertos,
              indice: indice,
              onSelecionar: (i) => setState(() => indice = i),
            ),
          ),
        ),
      );
    }

    void conferir(String aba, int total) {
      final badge = t.widget<Badge>(
        find.descendant(of: find.byTooltip(aba), matching: find.byType(Badge)),
      );
      expect(badge.isLabelVisible, total > 0);
      if (total > 0) expect((badge.label as Text).data, '$total');
    }

    Future<void> atualizar() async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      await t.pumpAndSettle();
    }

    Future<void> abrir(String aba) async {
      await t.tap(find.byTooltip(aba));
      await atualizar();
    }

    await t.pumpWidget(app('conta-a'));
    await atualizar();
    conferir('Início', 2);
    conferir('Duelos', 1);
    conferir('Perfil', 3);
    await abrir('Início');
    conferir('Início', 0);
    conferir('Duelos', 1);
    conferir('Perfil', 3);
    s.adicionar(AbaSocial.feed, '03');
    await atualizar();
    await abrir('Duelos');
    conferir('Início', 0);
    conferir('Duelos', 0);
    await abrir('Perfil');
    conferir('Perfil', 3);
    clasAbertos.value = true;
    await atualizar();
    conferir('Perfil', 0);
    clasAbertos.value = false;
    s.adicionar(AbaSocial.feed, '04');
    s.adicionar(AbaSocial.duelos, '02');
    await atualizar();
    conferir('Início', 1);
    conferir('Duelos', 1);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(app('conta-a'));
    await atualizar();
    conferir('Início', 1);
    conferir('Duelos', 1);
    conferir('Perfil', 0);

    await t.pumpWidget(app('conta-b'));
    await atualizar();
    conferir('Início', 4);
    conferir('Duelos', 2);
    conferir('Perfil', 3);
    expect(t.takeException(), isNull);
  });

  test(
    'consulta a contagem exata e o evento mais recente com os filtros',
    () async {
      final requisicoes = <http.Request>[];
      final client = SupabaseClient(
        'https://example.test',
        'test-key',
        httpClient: MockClient((request) async {
          requisicoes.add(request);
          return http.Response(
            '[{"id":"02","created_at":"2026-12-01T12:00:00Z"}]',
            200,
            headers: {'content-range': '0-0/72'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      final servico = ServicoContadoresAbas(_RedeHttp(client));
      final marca = (data: DateTime.utc(2026, 12, 1, 11), id: '01');
      for (final aba in AbaSocial.values) {
        final resultado = await servico.consultar(aba, marca);
        expect(resultado.total, 72);
        expect(resultado.ultima?.id, '02');
      }
      final feed = requisicoes[0].url.queryParameters;
      final duelos = requisicoes[1].url.queryParameters;
      final clas = requisicoes[2].url.queryParameters;
      expect(feed['visibility'], 'eq.public');
      expect(feed['user_id'], 'neq.usuario');
      expect(duelos['recipient'], 'eq.usuario');
      expect(duelos['kind'], 'eq.duel_invite');
      expect(duelos['strider_duels.status'], 'eq.open');
      expect(clas['sender_id'], 'neq.usuario');
      for (final requisicao in requisicoes) {
        final filtros = requisicao.url.queryParameters;
        expect(requisicao.method, 'GET');
        expect(requisicao.headers['prefer'], contains('count=exact'));
        expect(filtros['limit'], '1');
        expect(filtros['order'], startsWith('created_at.desc'));
        expect(filtros['or'], contains('id.gt.01'));
      }
    },
  );
}
