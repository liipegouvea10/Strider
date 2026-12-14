import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../ui/cores_strider.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:pasteboard/pasteboard.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;
import '../mapa/configuracao_mapbox.dart';
import 'dados_compartilhamento.dart';

abstract final class ExportacaoAtividade {
  static Future<Uint8List> capturar(GlobalKey key) async {
    await WidgetsBinding.instance.endOfFrame;
    final boundary = key.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) {
      throw StateError('Prévia indisponível');
    }
    final image = await boundary.toImage(pixelRatio: 3);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('Não foi possível gerar a imagem');
      return bytes.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  static Future<void> executar(int acao, Uint8List bytes, Rect origem) async {
    if (acao == 0) {
      await Pasteboard.writeImage(bytes);
    } else if (acao == 1) {
      await Gal.putImageBytes(
        bytes,
        name: 'Strider-${DateTime.now().millisecondsSinceEpoch}',
      );
    } else {
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/strider-${DateTime.now().microsecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          sharePositionOrigin: origem,
        ),
      );
    }
  }

  /// Snapshot nativo: capturar um PlatformView com RepaintBoundary fica vazio.
  static Future<Uint8List> mapa(DadosCompartilhamento dados) async {
    if (!ConfiguracaoMapbox.configurado || dados.coordenadas.length < 2) {
      throw StateError(
        'Esta atividade não possui mapa geográfico disponível. Use um adesivo.',
      );
    }
    final loaded = Completer<void>();
    final snapshot = await mb.Snapshotter.create(
      options: mb.MapSnapshotOptions(
        size: mb.Size(width: 360, height: 420),
        pixelRatio: 3,
        showsLogo: true,
        showsAttribution: true,
      ),
      onStyleLoadedListener: (_) {
        if (!loaded.isCompleted) loaded.complete();
      },
      onMapLoadErrorListener: (_) {
        if (!loaded.isCompleted) {
          loaded.completeError(StateError('Não foi possível carregar o mapa'));
        }
      },
    );
    try {
      await Future.wait<void>([
        loaded.future.timeout(const Duration(seconds: 25)),
        snapshot.setStyleURI('mapbox://styles/mapbox/dark-v11'),
      ]);
      final coords = dados.coordenadas
          .map((p) => mb.Point(coordinates: mb.Position(p.dx, p.dy)))
          .toList();
      await snapshot.setCamera(
        await snapshot.camera(
          coordinates: coords,
          padding: mb.MbxEdgeInsets(top: 32, left: 32, bottom: 45, right: 32),
          bearing: 0,
          pitch: 0,
        ),
      );
      await snapshot.addSource(
        mb.GeoJsonSource(
          id: 'share-route',
          data: jsonEncode({
            'type': 'Feature',
            'properties': <String, dynamic>{},
            'geometry': {
              'type': 'LineString',
              'coordinates': dados.coordenadas
                  .map((p) => [p.dx, p.dy])
                  .toList(),
            },
          }),
        ),
      );
      for (final layer in [('glow', 13.0, 0.25), ('line', 5.0, 1.0)]) {
        await snapshot.addLayer(
          mb.LineLayer(
            id: layer.$1,
            sourceId: 'share-route',
            lineColor: verdeStrider.toARGB32(),
            lineWidth: layer.$2,
            lineOpacity: layer.$3,
            lineCap: mb.LineCap.ROUND,
            lineJoin: mb.LineJoin.ROUND,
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
}
