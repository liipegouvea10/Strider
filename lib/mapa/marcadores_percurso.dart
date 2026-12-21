import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../ui/cores_strider.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;

const corPercurso = verdeStrider;

enum MarcadorPercurso { largada, chegada, largadaEChegada }

Future<mb.StyleImage> imagemMarcadorPercurso(
  MarcadorPercurso tipo, {
  bool trechoVisivel = false,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(2);
  const centro = Offset(36, 27);
  desenharMarcadorPercurso(canvas, centro, tipo, trechoVisivel: trechoVisivel);
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(144, 108);
    try {
      return await mb.StyleImage.fromImage(image);
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

void desenharMarcadorPercurso(
  Canvas canvas,
  Offset centro,
  MarcadorPercurso tipo, {
  bool rotular = true,
  bool trechoVisivel = false,
}) {
  if (tipo == MarcadorPercurso.largadaEChegada) {
    _desenharBandeira(
      canvas,
      centro.translate(-9, 0),
      largada: true,
      rotular: rotular,
      trechoVisivel: trechoVisivel,
    );
    _desenharBandeira(
      canvas,
      centro.translate(9, 0),
      largada: false,
      rotular: rotular,
      trechoVisivel: trechoVisivel,
    );
  } else {
    _desenharBandeira(
      canvas,
      centro,
      largada: tipo == MarcadorPercurso.largada,
      rotular: rotular,
      trechoVisivel: trechoVisivel,
    );
  }
}

void _desenharBandeira(
  Canvas canvas,
  Offset centro, {
  required bool largada,
  required bool rotular,
  required bool trechoVisivel,
}) {
  const fundo = Color(0xF21E1E1E);
  final paint = Paint()..color = largada ? corPercurso : fundo;
  canvas.drawCircle(centro, 8, paint);
  canvas.drawCircle(
    centro,
    8,
    Paint()
      ..color = largada ? const Color(0xFF1C1C1C) : Colors.white
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke,
  );

  final x = centro.dx - 3;
  final y = centro.dy - 4;
  paint.color = largada ? Colors.black : Colors.white;
  canvas.drawRect(Rect.fromLTWH(x, y, 1, 9), paint);
  if (largada) {
    final bandeira = Path()
      ..moveTo(x + 1, y)
      ..lineTo(x + 7, y + 1)
      ..lineTo(x + 5.5, y + 3)
      ..lineTo(x + 7, y + 5)
      ..lineTo(x + 1, y + 4)
      ..close();
    canvas.drawPath(bandeira, paint);
  } else {
    for (var linha = 0; linha < 3; linha++) {
      for (var coluna = linha % 2; coluna < 4; coluna += 2) {
        canvas.drawRect(
          Rect.fromLTWH(x + 1 + coluna * 1.6, y + linha * 1.6, 1.6, 1.6),
          paint,
        );
      }
    }
  }

  if (!rotular) return;
  final rotulo = TextPainter(
    text: TextSpan(
      text: trechoVisivel
          ? (largada ? 'Início visível' : 'Fim visível')
          : (largada ? 'Largada' : 'Chegada'),
      style: const TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final origem = Offset(
    centro.dx - rotulo.width / 2,
    largada ? centro.dy - 12 - rotulo.height : centro.dy + 12,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      (origem & rotulo.size).inflate(3),
      const Radius.circular(5),
    ),
    paint..color = fundo,
  );
  rotulo.paint(canvas, origem);
  rotulo.dispose();
}
