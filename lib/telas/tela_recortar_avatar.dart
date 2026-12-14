import 'package:strider/l10n/texto_strider.dart';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Editor restrito ao avatar: exporta um quadrado sem distorção para o
/// processamento circular e a remoção de metadados já usados no upload.
class TelaRecortarAvatar extends StatefulWidget {
  const TelaRecortarAvatar({super.key, required this.bytes});
  final Uint8List bytes;

  @override
  State<TelaRecortarAvatar> createState() => _TelaRecortarAvatarState();
}

class _TelaRecortarAvatarState extends State<TelaRecortarAvatar> {
  ui.Image? _image;
  Object? _error;
  double _zoom = 1, _initialZoom = 1, _side = 1;
  Offset _offset = Offset.zero, _anchor = Offset.zero;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      try {
        final frame = await codec.getNextFrame();
        if (!mounted) {
          frame.image.dispose();
          return;
        }
        setState(() => _image = frame.image);
      } finally {
        codec.dispose();
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  double get _base => math.max(_side / _image!.width, _side / _image!.height);

  Offset _clamp(Offset offset, double scale) {
    final x = math.max(0.0, (_image!.width * scale - _side) / 2);
    final y = math.max(0.0, (_image!.height * scale - _side) / 2);
    return Offset(offset.dx.clamp(-x, x), offset.dy.clamp(-y, y));
  }

  Rect get _source {
    final scale = _base * _zoom;
    final center =
        Offset(_image!.width / 2, _image!.height / 2) - _offset / scale;
    return Rect.fromCenter(
      center: center,
      width: _side / scale,
      height: _side / scale,
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImageRect(
      _image!,
      _source,
      const Rect.fromLTWH(0, 0, 512, 512),
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    ui.Image? output;
    try {
      output = await picture.toImage(512, 512);
      final data = await output.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Não foi possível recortar a foto.');
      if (mounted) {
        Navigator.pop(
          context,
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: TextoStrider(
              'Não foi possível recortar a foto. Tente novamente.',
            ),
          ),
        );
      }
    } finally {
      output?.dispose();
      picture.dispose();
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(title: const TextoStrider('Ajustar foto')),
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(20),
              child: TextoStrider(
                'Arraste e use dois dedos para ajustar o zoom.',
                textAlign: TextAlign.center,
              ),
            ),
            Expanded(
              child: Center(
                child: _error != null
                    ? const TextoStrider('Não foi possível abrir esta foto.')
                    : _image == null
                    ? const CircularProgressIndicator()
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          _side = math.min(
                            360.0,
                            math.min(
                              constraints.maxWidth - 32,
                              constraints.maxHeight,
                            ),
                          );
                          _offset = _clamp(_offset, _base * _zoom);
                          return Semantics(
                            label:
                                'Foto de perfil. Arraste para posicionar e faça pinça para ampliar.',
                            child: SizedBox.square(
                              dimension: _side,
                              child: GestureDetector(
                                onScaleStart: _saving
                                    ? null
                                    : (details) {
                                        _initialZoom = _zoom;
                                        _anchor =
                                            (details.localFocalPoint -
                                                Offset(_side / 2, _side / 2) -
                                                _offset) /
                                            (_base * _zoom);
                                      },
                                onScaleUpdate: _saving
                                    ? null
                                    : (details) => setState(() {
                                        _zoom = (_initialZoom * details.scale)
                                            .clamp(1.0, 5.0);
                                        _offset = _clamp(
                                          details.localFocalPoint -
                                              Offset(_side / 2, _side / 2) -
                                              _anchor * (_base * _zoom),
                                          _base * _zoom,
                                        );
                                      }),
                                child: ClipOval(
                                  child: CustomPaint(
                                    painter: _AvatarPainter(_image!, _source),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _image == null || _saving ? null : _save,
                  child: _saving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const TextoStrider('Salvar foto'),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _AvatarPainter extends CustomPainter {
  const _AvatarPainter(this.image, this.source);
  final ui.Image image;
  final Rect source;
  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
    image,
    source,
    Offset.zero & size,
    Paint()..filterQuality = FilterQuality.medium,
  );
  @override
  bool shouldRepaint(_AvatarPainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.source != source;
}
