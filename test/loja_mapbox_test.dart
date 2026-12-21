import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:strider/ui/loja_destaque.dart';
import 'package:strider/ui/strider_ui.dart';
import 'package:strider/mapa/configuracao_mapbox.dart';
import 'package:strider/mapa/mapa_corrida_mapbox.dart';
import 'package:strider/mapa/percurso_reproduzivel.dart';

void main() {
  test('rota GeoJSON preserva longitude/latitude e não inventa segmentos', () {
    expect(geometriaRotaMapbox([])['features'], isEmpty);
    expect(geometriaRotaMapbox([const LatLng(-23, -43)])['features'], isEmpty);
    final data = geometriaRotaMapbox([
      const LatLng(-23, -43),
      const LatLng(-23.1, -43.1),
    ]);
    final geometry = (data['features'] as List).single['geometry'];
    expect(geometry['coordinates'], [
      [-43.0, -23.0],
      [-43.1, -23.1],
    ]);
    expect(geometry['type'], 'LineString');
  });
  test('um intervalo sem GPS quebra a linha e não entra na reprodução', () {
    final rota = coordenadasRotaMapbox([
      {'lat': 0, 'lng': 0},
      {'lat': 0, 'lng': .001},
      {'lat': 0, 'lng': .1, 'segment_start': 1},
      {'lat': 0, 'lng': .101},
    ]);
    final linhas = geometriaRotaMapbox(rota)['features'] as List;
    expect(linhas.map((linha) => linha['geometry']['coordinates']), [
      [
        [0, 0],
        [.001, 0],
      ],
      [
        [.1, 0],
        [.101, 0],
      ],
    ]);
    final percurso = PercursoReproduzivel(rota);
    expect(percurso.posicaoEm(.49).longitude, closeTo(.00098, 1e-8));
    expect(percurso.posicaoEm(.51).longitude, closeTo(.10002, 1e-8));
  });

  test('configuração aceita apenas token público e recusa segredo', () {
    expect(ConfiguracaoMapbox.tokenValido(''), isFalse);
    expect(
      ConfiguracaoMapbox.tokenValido('sk.credencial-secreta-de-teste'),
      isFalse,
    );
    expect(
      ConfiguracaoMapbox.tokenValido('pk.token-publico-ficticio-para-teste'),
      isTrue,
    );
  });
  test('largada e chegada usam apenas os extremos registrados da rota', () {
    const largada = LatLng(-23, -43);
    const meio = LatLng(-23.2, -43.4);
    const chegada = LatLng(-23.1, -43.3);
    expect(extremosRotaMapbox([])['features'], isEmpty);
    expect(extremosRotaMapbox([largada])['features'], isEmpty);
    final extremos =
        extremosRotaMapbox([largada, meio, chegada])['features'] as List;
    expect(extremos.map((f) => f['properties']['marcador']), [
      'largada',
      'chegada',
    ]);
    expect(extremos.map((f) => f['geometry']['coordinates']), [
      [-43.0, -23.0],
      [-43.3, -23.1],
    ]);
    final circular =
        extremosRotaMapbox([largada, meio, largada])['features'] as List;
    expect(circular.single['properties']['marcador'], 'largadaEChegada');
    expect(circular.single['geometry']['coordinates'], [-43.0, -23.0]);
  });
  test('reprodução avança pela distância, preservando curvas e extremos', () {
    const largada = LatLng(0, 0);
    const curva = LatLng(0, .001);
    const chegada = LatLng(0, .004);
    final percurso = PercursoReproduzivel([largada, largada, curva, chegada]);
    expect(percurso.disponivel, isTrue);
    expect(percurso.posicaoEm(0), largada);
    expect(percurso.posicaoEm(.25).longitude, closeTo(curva.longitude, 1e-10));
    expect(percurso.posicaoEm(.50).longitude, closeTo(.002, 1e-10));
    expect(percurso.posicaoEm(1), chegada);
    expect(PercursoReproduzivel([largada, largada]).disponivel, isFalse);
  });
  test(
    'reprodução aceita volta ao ponto de largada e cruza o meridiano 180',
    () {
      const largada = LatLng(0, 179.9), virada = LatLng(0, -179.9);
      final circuito = PercursoReproduzivel([largada, virada, largada]);
      expect(circuito.disponivel, isTrue);
      expect(circuito.posicaoEm(.25).longitude.abs(), closeTo(180, 1e-10));
      expect(
        circuito.posicaoEm(.5).longitude,
        closeTo(virada.longitude, 1e-10),
      );
      expect(circuito.posicaoEm(1), largada);
    },
  );
  testWidgets('ambos CTAs da loja abrem o mesmo modal sem alterar navegação', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: Builder(
          builder: (context) {
            void open() => showModalBottomSheet<void>(
              context: context,
              builder: (_) => const SizedBox(
                height: 200,
                child: Center(child: Text('Modal da Loja')),
              ),
            );
            return Scaffold(
              appBar: AppBar(actions: [IconeLojaDestaque(onPressed: open)]),
              body: BannerLojaStrider(onPressed: open),
            );
          },
        ),
      ),
    );
    for (final finder in [
      find.byTooltip('Loja Strider'),
      find.text('Acessar Loja'),
    ]) {
      await tester.tap(finder);
      await tester.pumpAndSettle();
      expect(find.text('Modal da Loja'), findsOneWidget);
      Navigator.of(tester.element(find.text('Modal da Loja'))).pop();
      await tester.pumpAndSettle();
    }
  });
  testWidgets('banner cabe em 320px com fonte ampliada', (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: StriderUI.theme,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: BannerLojaStrider(onPressed: () {}),
            ),
          ),
        ),
      ),
    );
    expect(
      find.text('Personalize seu perfil com molduras exclusivas'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'sem token informa indisponibilidade sem criar mapa nativo ou pedir localização',
    (tester) async {
      if (ConfiguracaoMapbox.configurado) return;
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MapaCorridaMapbox(posicao: LatLng(-23, -43), rota: []),
          ),
        ),
      );
      expect(find.textContaining('O GPS continua disponível'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
