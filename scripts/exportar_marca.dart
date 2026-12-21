// Run explicitly with: flutter test scripts/exportar_marca.dart
// Add --dart-define=STRIDER_NATAL=true to export the seasonal icons.
// Then run: dart run flutter_launcher_icons -f pubspec.yaml
// Exports launcher sources from the official runner asset.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:strider/ui/cores_strider.dart';
import 'package:image/image.dart' as img;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('export official Strider emblem without blurred shadows', () async {
    const natal = bool.fromEnvironment('STRIDER_NATAL');
    const soRelogio = bool.fromEnvironment('STRIDER_WATCH_ICON_ONLY');
    const soGoogle = bool.fromEnvironment('STRIDER_GOOGLE_ICON_ONLY');
    final asset = await rootBundle.load('assets/brand/strider-runner.png');
    final codec = await ui.instantiateImageCodec(asset.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    final runner = frame.image;
    Future<void> render(
      String path,
      int size, {
      bool adaptive = false,
      double escala = .76,
      bool original = false,
      bool fundoTransparente = false,
      bool semAlfa = false,
    }) async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      if (!adaptive && !fundoTransparente) {
        canvas.drawColor(const Color(0xFF111111), BlendMode.src);
      }
      final comTouca = natal && !original;
      final side = size * (adaptive ? (comTouca ? .44 : .625) : escala);
      final margem = (size - side) / 2;
      // Center the seasonal silhouette inside Android's circular mask.
      final deslocamento = comTouca
          ? (adaptive ? const Offset(.073, .043) : const Offset(0, .064))
          : Offset.zero;
      canvas.translate(
        margem + side * deslocamento.dx,
        margem + side * deslocamento.dy,
      );
      canvas.drawImageRect(
        runner,
        Rect.fromLTWH(0, 0, runner.width.toDouble(), runner.height.toDouble()),
        Rect.fromLTWH(0, 0, side, side),
        Paint()
          ..filterQuality = FilterQuality.high
          ..colorFilter = const ColorFilter.mode(
            verdeStrider,
            BlendMode.modulate,
          ),
      );
      if (comTouca) {
        canvas.scale(side / 100);
        _desenharTouca(canvas);
      }
      final picture = recorder.endRecording();
      final image = await picture.toImage(size, size);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final png = bytes!.buffer.asUint8List();
      await File(path).writeAsBytes(
        semAlfa
            ? img.encodePng(img.decodePng(png)!.convert(numChannels: 3))
            : png,
      );
      image.dispose();
      picture.dispose();
    }

    if (!soGoogle && !soRelogio) {
      await render(
        'assets/brand/strider-icon.png',
        1024,
        escala: natal ? .68 : .76,
      );
      await render('assets/brand/strider-adaptive.png', 1024, adaptive: true);
      await render(
        'assets/store/strider-icon-original.png',
        1024,
        original: true,
      );
      await render(
        'assets/store/strider-icon-apple-1024.png',
        1024,
        escala: natal ? .68 : .76,
      );
    }
    if (!soRelogio) {
      await render(
        'assets/store/strider-icon-google-512.png',
        512,
        escala: .68,
      );
    }
    if (!soGoogle) {
      await render(
        'ios/StriderWatch/Assets.xcassets/AppIcon.appiconset/icon.png',
        1024,
        escala: natal ? .59 : .66,
        semAlfa: true,
      );
      await render(
        'ios/StriderWatch/Assets.xcassets/StriderLogo.imageset/strider.png',
        192,
        escala: .92,
        original: true,
        fundoTransparente: true,
      );
    }
    runner.dispose();
    codec.dispose();
  });
}

// Coordinates relative to the official runner, on a 100-by-100 canvas.
void _desenharTouca(Canvas canvas) {
  final touca = Path()
    ..moveTo(66.4, 7.1)
    ..cubicTo(64.1, 3.7, 64.4, .2, 63.3, -2.1)
    ..cubicTo(60.3, -3, 57.5, -.4, 54.3, 2.8)
    ..cubicTo(55.3, -7.3, 64.5, -13.5, 71.5, -13.5)
    ..cubicTo(78.7, -13.5, 84.2, -8.4, 86.4, -.1)
    ..lineTo(66.4, 7.1)
    ..close();
  canvas.drawPath(touca, Paint()..color = const Color(0xFFE12938));
  final faixa = Path()
    ..moveTo(66.2, 2.9)
    ..cubicTo(70.7, -1.3, 79.7, -2.6, 85.1, -2.1)
    ..cubicTo(87.7, -1.9, 89.3, 1.5, 88.5, 4.3)
    ..cubicTo(88.2, 5.6, 86.8, 6.0, 85.7, 5.9)
    ..cubicTo(79.2, 5.2, 73.8, 6.5, 68.4, 9.6)
    ..cubicTo(65.4, 11.3, 63.5, 5.5, 66.2, 2.9)
    ..close();
  final branco = Paint()..color = const Color(0xFFFFF8F3);
  canvas.drawPath(faixa, branco);
  canvas.drawCircle(const Offset(54.1, 3.7), 3.8, branco);
}
