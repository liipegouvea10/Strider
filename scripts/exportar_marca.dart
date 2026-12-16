// Run explicitly with: flutter test scripts/exportar_marca.dart
// Exports launcher sources from the official runner asset.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:strider/ui/cores_strider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('export official Strider emblem without blurred shadows', () async {
    final asset = await rootBundle.load('assets/brand/strider-runner.png');
    final codec = await ui.instantiateImageCodec(asset.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    final runner = frame.image;
    Future<void> render(String path, int size, {bool adaptive = false}) async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      if (!adaptive) {
        canvas.drawColor(const Color(0xFF111111), BlendMode.src);
      }
      final side = size * (adaptive ? .625 : .76);
      canvas.translate((size - side) / 2, (size - side) / 2);
      canvas.drawImageRect(
        runner,
        Rect.fromLTWH(0, 0, runner.width.toDouble(), runner.height.toDouble()),
        Rect.fromLTWH(0, 0, side, side),
        Paint()
          ..filterQuality = FilterQuality.high
          ..colorFilter = const ColorFilter.mode(verdeStrider, BlendMode.modulate),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(size, size);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(path).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
      picture.dispose();
    }

    await render('assets/brand/strider-icon.png', 1024);
    await render('assets/brand/strider-adaptive.png', 1024, adaptive: true);
    await render('assets/store/strider-icon-original.png', 1024);
    await render('assets/store/strider-icon-apple-1024.png', 1024);
    await render('assets/store/strider-icon-google-512.png', 512);
    runner.dispose();
    codec.dispose();
  });
}
