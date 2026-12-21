import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:pasteboard/pasteboard.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../mapa/configuracao_mapbox.dart';
import '../mapa/snapshot_percurso.dart';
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
    return snapshotPercurso(
      dados.coordenadas,
      inicios: dados.inicios,
      largura: 360,
      altura: 420,
      densidade: 3,
    );
  }
}
