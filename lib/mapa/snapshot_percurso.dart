import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;

import 'package:latlong2/latlong.dart';

import 'mapa_corrida_mapbox.dart' show extremosRotaMapbox, geometriaRotaMapbox;
import 'trechos_percurso.dart';
import 'marcadores_percurso.dart';

/// Renderiza o percurso sobre o mapa sem montar uma view nativa na tela.
Future<Uint8List> snapshotPercurso(
  List<Offset> coordenadas, {
  required double largura,
  required double altura,
  required double densidade,
  String estilo = 'mapbox://styles/mapbox/dark-v11',
  bool mostrarMarcadores = false,
  Set<int> inicios = const {},
}) async {
  final loaded = Completer<void>();
  final snapshot = await mb.Snapshotter.create(
    options: mb.MapSnapshotOptions(
      size: mb.Size(width: largura, height: altura),
      pixelRatio: densidade,
      showsLogo: true,
      showsAttribution: true,
    ),
    onStyleLoadedListener: (_) {
      if (!loaded.isCompleted) loaded.complete();
    },
    onMapLoadErrorListener: (evento) {
      if (!loaded.isCompleted && evento.type == mb.MapLoadErrorType.STYLE) {
        loaded.completeError(StateError('Não foi possível carregar o mapa'));
      }
    },
  );
  try {
    await Future.wait<void>([
      loaded.future.timeout(const Duration(seconds: 25)),
      snapshot.setStyleURI(estilo),
    ]);
    final coords = coordenadas
        .map((p) => mb.Point(coordinates: mb.Position(p.dx, p.dy)))
        .toList();
    await snapshot.setCamera(
      await snapshot.camera(
        coordinates: coords,
        padding: mostrarMarcadores
            ? mb.MbxEdgeInsets(top: 36, left: 44, bottom: 46, right: 44)
            : mb.MbxEdgeInsets(top: 32, left: 32, bottom: 45, right: 32),
        bearing: 0,
        pitch: 0,
      ),
    );
    final rota = [
      for (final (i, p) in coordenadas.indexed)
        inicios.contains(i) ? InicioTrecho(p.dy, p.dx) : LatLng(p.dy, p.dx),
    ];
    await snapshot.addSource(
      mb.GeoJsonSource(
        id: 'share-route',
        data: jsonEncode(geometriaRotaMapbox(rota)),
      ),
    );
    for (final layer in [
      ('outline', 8.0, 0.85, 0xFF10291C),
      ('line', 5.0, 1.0, corPercurso.toARGB32()),
    ]) {
      await snapshot.addLayer(
        mb.LineLayer(
          id: layer.$1,
          sourceId: 'share-route',
          lineColor: layer.$4,
          lineWidth: layer.$2,
          lineOpacity: layer.$3,
          lineCap: mb.LineCap.ROUND,
          lineJoin: mb.LineJoin.ROUND,
        ),
      );
    }
    if (mostrarMarcadores) {
      for (final tipo in MarcadorPercurso.values) {
        await snapshot.addImage(
          tipo.name,
          2,
          await imagemMarcadorPercurso(tipo, trechoVisivel: true),
        );
      }
      await snapshot.addSource(
        mb.GeoJsonSource(
          id: 'share-route-endpoints',
          data: jsonEncode(
            extremosRotaMapbox([
              for (final ponto in coordenadas) LatLng(ponto.dy, ponto.dx),
            ]),
          ),
        ),
      );
      await snapshot.addLayer(
        mb.SymbolLayer(
          id: 'share-route-flags',
          sourceId: 'share-route-endpoints',
          iconImageExpression: ['get', 'marcador'],
          iconAllowOverlap: true,
          iconIgnorePlacement: true,
        ),
      );
    }
    final bytes = await snapshot.start().timeout(const Duration(seconds: 30));
    if (bytes == null) throw StateError('Mapa indisponível');
    return bytes;
  } finally {
    await snapshot.dispose();
  }
}
