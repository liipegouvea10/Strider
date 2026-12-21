import 'dart:async';
import 'package:strider/planilhas/modelo_planilha.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strider/mapa/mapa_corrida_mapbox.dart';
import 'package:strider/telas/tela_gps.dart';
import 'package:strider/telas/tela_salvar_atividade.dart';
import 'package:strider/modelos/parciais_corrida.dart';
import 'package:strider/servico_armazenamento.dart';
import 'package:strider/ui/metricas_corrida.dart';
import 'package:strider/ui/strider_ui.dart';

void main() {
  testWidgets('botão no GPS alterna mapa e métricas em uma tela estreita', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'strider.preparacao_corrida.v1': true,
    });
    final pasta = await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final pasta = await Directory.systemTemp.createTemp('strider_gps_teste_');
      await databaseFactory.setDatabasesPath(pasta.path);
      await ServicoArmazenamento.carregarTreinoEmAndamento('visitante');
      return pasta;
    });
    addTearDown(() async {
      await ServicoArmazenamento.fechar();
      await pasta!.delete(recursive: true);
    });
    const tts = MethodChannel('flutter_tts');
    final messenger = tester.binding.defaultBinaryMessenger;
    const gps = MethodChannel('flutter.baseflow.com/geolocator');
    const gpsUpdates = MethodChannel(
      'flutter.baseflow.com/geolocator_service_updates',
    );
    var permissaoGps = 0;
    messenger.setMockMethodCallHandler(gps, (call) async {
      return switch (call.method) {
        'checkPermission' => permissaoGps,
        'getCurrentPosition' => {'latitude': -22.9, 'longitude': -43.17},
        'isLocationServiceEnabled' => true,
        _ => null,
      };
    });
    messenger.setMockMethodCallHandler(gpsUpdates, (_) async => null);
    messenger.setMockMethodCallHandler(tts, (_) async => null);
    addTearDown(() {
      messenger.setMockMethodCallHandler(gps, null);
      messenger.setMockMethodCallHandler(gpsUpdates, null);
    });
    addTearDown(() => messenger.setMockMethodCallHandler(tts, null));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final plataformaOriginal = GeolocatorPlatform.instance;
    final rastreamento = _GpsSimulado();
    addTearDown(() async {
      GeolocatorPlatform.instance = plataformaOriginal;
      for (final stream in rastreamento.streams) {
        if (!stream.isClosed) await stream.close();
      }
    });

    final app = MaterialApp(
      theme: StriderUI.theme,
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        minScaleFactor: 1.5,
        maxScaleFactor: 1.5,
        child: child!,
      ),
      home: const TelaGps(),
    );
    await tester.runAsync(() async {
      await tester.pumpWidget(app);
      await ServicoArmazenamento.carregarTreinoEmAndamento('visitante');
    });
    await tester.pumpAndSettle();

    final mapa = find.byType(MapaCorridaMapbox);
    final painel = find.byType(MetricasCorrida);
    expect(
      find.descendant(of: painel, matching: find.byTooltip('Ampliar métricas')),
      findsOneWidget,
    );
    final alturaComMapa = tester.getSize(painel).height;
    expect(mapa, findsOneWidget);
    expect(find.text('KCAL QUEIMADAS'), findsNothing);
    expect(
      tester.getBottomLeft(mapa).dy,
      lessThanOrEqualTo(tester.getTopLeft(painel).dy),
    );
    expect(
      tester.getBottomLeft(painel).dy,
      lessThan(tester.getTopLeft(find.text('INICIAR CORRIDA')).dy),
    );
    await tester.tap(find.byTooltip('Ampliar métricas'));
    await tester.pumpAndSettle();

    expect(mapa, findsNothing);
    expect(tester.getSize(painel).height, greaterThan(alturaComMapa));
    for (final rotulo in ['DISTÂNCIA', 'TEMPO', 'RITMO', 'KCAL QUEIMADAS']) {
      expect(find.text(rotulo).hitTestable(), findsOneWidget);
    }
    expect(find.text('INICIAR CORRIDA'), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);

    await tester.tap(find.byTooltip('Mostrar mapa'));
    await tester.pumpAndSettle();
    expect(mapa, findsOneWidget);
    expect(tester.getSize(painel).height, alturaComMapa);
    expect(find.text('00:00'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    permissaoGps = 2;
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: StriderUI.theme,
          home: TelaGps(
            iniciarGuiado: true,
            treino: TreinoPlanilha('hoje', 1, DateTime.now(), 'Corrida leve', [
              (nome: 'Aquecimento', segundos: 300, km: 0.0),
            ]),
          ),
        ),
      );
      await ServicoArmazenamento.carregarTreinoEmAndamento('visitante');
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('PREPARE-SE'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('INICIAR CORRIDA'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await ServicoArmazenamento.gravarTreinoEmAndamento('visitante', {
        'id': 'em-andamento',
        'iniciada': '2026-12-16T03:00:00Z',
        'ms': 720000,
        'km': 2.0,
        'kcal': 92.0,
        'rota': [
          {'lat': -22.9, 'lng': -43.17},
          {'lat': -22.91, 'lng': -43.18},
        ],
        'parciais': ParciaisCorrida().checkpoint(),
        'anticheat': [0, 0, 0, 0, null],
        'ultimo_km': 2,
      });
      await tester.pumpWidget(app);
      await ServicoArmazenamento.carregarTreinoEmAndamento('visitante');
    });
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Ampliar métricas'));
    await tester.pumpAndSettle();
    expect(mapa, findsNothing);
    expect(find.text('2.00'), findsOneWidget);
    expect(find.text('12:00'), findsOneWidget);
    expect(find.text('Corrida pausada'), findsOneWidget);
    expect(find.text('Retomar').hitTestable(), findsOneWidget);
    expect(find.text('Encerrar').hitTestable(), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Encerrar'),
        matching: find.byType(OutlinedButton),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Mostrar mapa'));
    await tester.pumpAndSettle();
    expect(tester.widget<MapaCorridaMapbox>(mapa).rota, hasLength(2));
    expect(find.text('2.00'), findsOneWidget);
    expect(find.text('12:00'), findsOneWidget);
    await tester.tap(find.text('Encerrar'));
    await tester.pumpAndSettle();
    expect(find.byType(TelaSalvarAtividade), findsOneWidget);
    await tester.tap(find.byTooltip('Voltar para a corrida'));
    await tester.pumpAndSettle();
    expect(find.text('Corrida pausada'), findsOneWidget);
    expect(find.text('12:00'), findsOneWidget);

    GeolocatorPlatform.instance = rastreamento;
    await tester.tap(find.text('Retomar'));
    await tester.pumpAndSettle();
    expect(find.text('Pausar').hitTestable(), findsOneWidget);
    expect(find.text('Encerrar'), findsNothing);
    expect(find.text('Retomar'), findsNothing);
    expect(rastreamento.streams, hasLength(1));
    await tester.runAsync(() async {
      rastreamento.streams.single.addError(StateError('GPS indisponível'));
      await ServicoArmazenamento.carregarTreinoEmAndamento('visitante');
    });
    await tester.pumpAndSettle();
    final aviso = find.textContaining('Sinal GPS interrompido');
    expect(aviso, findsOneWidget);
    expect(
      tester.getBottomLeft(aviso).dy,
      lessThan(tester.getTopLeft(mapa).dy),
    );
    expect(find.text('Retomar').hitTestable(), findsOneWidget);
    expect(find.text('Encerrar').hitTestable(), findsOneWidget);

    rastreamento.ligado = false;
    await tester.tap(find.text('Retomar'));
    await tester.pumpAndSettle();
    expect(find.text('Corrida pausada'), findsOneWidget);
    expect(rastreamento.streams, hasLength(1));

    rastreamento.ligado = true;
    await tester.runAsync(() async {
      await tester.tap(find.text('Retomar'));
      await ServicoArmazenamento.carregarTreinoEmAndamento('visitante');
    });
    await tester.pumpAndSettle();
    expect(rastreamento.streams, hasLength(2));
    expect(find.text('Pausar').hitTestable(), findsOneWidget);
    expect(aviso, findsNothing);

    await tester.runAsync(() async {
      await rastreamento.streams.last.close();
      await ServicoArmazenamento.carregarTreinoEmAndamento('visitante');
    });
    await tester.pumpAndSettle();
    expect(aviso, findsOneWidget);
    expect(find.text('Corrida pausada'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Retomar'));
      await ServicoArmazenamento.carregarTreinoEmAndamento('visitante');
    });
    await tester.pumpAndSettle();
    expect(rastreamento.streams, hasLength(3));
    await tester.runAsync(() async {
      await tester.tap(find.text('Pausar'));
      await ServicoArmazenamento.carregarTreinoEmAndamento('visitante');
    });
    await tester.pumpAndSettle();
    expect(find.text('Corrida pausada'), findsOneWidget);
    expect(find.text('Retomar').hitTestable(), findsOneWidget);
    expect(find.text('Encerrar').hitTestable(), findsOneWidget);
    expect(find.text('Pausar'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    GeolocatorPlatform.instance = plataformaOriginal;
    await tester.runAsync(() async {
      await ServicoArmazenamento.gravarTreinoEmAndamento('visitante', {
        'id': 'pedal-gps',
        'iniciada': '2026-12-16T03:00:00Z',
        'modalidade': 'cycle',
        'kcal': 0.0,
        'ms': 720000,
        'km': 0.0,
        'rota': [],
        'parciais': ParciaisCorrida().checkpoint(),
        'anticheat': [0, 0, 0, 0, null],
      });
      await tester.pumpWidget(app);
      await ServicoArmazenamento.carregarTreinoEmAndamento('visitante');
    });
    await tester.pumpAndSettle();
    GeolocatorPlatform.instance = rastreamento;
    await tester.runAsync(() async {
      await tester.tap(find.text('Retomar'));
      await ServicoArmazenamento.carregarTreinoEmAndamento('visitante');
    });
    await tester.pumpAndSettle();

    Position fix(int segundo, double longitude) => Position(
      latitude: -22.9,
      longitude: longitude,
      timestamp: DateTime.utc(2026, 12, 16, 3, 12, segundo),
      accuracy: 4,
      altitude: 20,
      altitudeAccuracy: 2,
      heading: 90,
      headingAccuracy: 2,
      speed: 4,
      speedAccuracy: .2,
    );
    final streamPedal = rastreamento.streams.last;
    for (final p in [
      fix(0, -43.1700),
      fix(15, -43.1694),
      fix(45, -43.1500),
      fix(60, -43.1494),
    ]) {
      await tester.runAsync(() async {
        streamPedal.add(p);
        await ServicoArmazenamento.carregarTreinoEmAndamento('visitante');
      });
      await tester.pump();
    }
    final km =
        (Geolocator.distanceBetween(-22.9, -43.1700, -22.9, -43.1694) +
            Geolocator.distanceBetween(-22.9, -43.1500, -22.9, -43.1494)) /
        1000;
    final rotaPedal = tester.widget<MapaCorridaMapbox>(mapa).rota;
    expect(rotaPedal, hasLength(4));
    expect(geometriaRotaMapbox(rotaPedal)['features'], hasLength(2));
    final metricas = tester.widget<MetricasCorrida>(painel);
    expect(metricas.tempoMovimento, '00:30');
    expect(metricas.ritmo, '${(km * 3600 / 30).toStringAsFixed(1)} km/h');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _GpsSimulado extends GeolocatorPlatform {
  final streams = <StreamController<Position>>[];
  bool ligado = true;

  @override
  Stream<ServiceStatus> getServiceStatusStream() => const Stream.empty();

  @override
  Future<bool> isLocationServiceEnabled() async => ligado;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    final controller = StreamController<Position>.broadcast();
    streams.add(controller);
    return controller.stream;
  }
}
