import 'dart:math' as math;
import 'midias_atividade.dart';
import 'package:flutter/material.dart';
import '../servico_social.dart';
import 'strider_ui.dart';

String tempoFeed(num seconds) {
  final s = seconds.toInt();
  return s >= 3600
      ? '${s ~/ 3600}h ${(s % 3600) ~/ 60}min'
      : '${s ~/ 60}min ${s % 60}s';
}

String paceFeed(num km, num seconds) {
  if (km <= 0) return '—';
  final s = (seconds / km).round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

String quandoFeed(String value) {
  final date = DateTime.parse(value).toLocal();
  final age = DateTime.now().difference(date);
  if (age.inMinutes < 1) return 'Agora';
  if (age.inHours < 1) return 'Há ${age.inMinutes} min';
  if (age.inDays < 1) return 'Há ${age.inHours} h';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class FotoFeed extends StatefulWidget {
  const FotoFeed({super.key, required this.path});
  final String path;
  @override
  State<FotoFeed> createState() => _FotoFeedState();
}

class _FotoFeedState extends State<FotoFeed> {
  late Future<String> _url;
  @override
  void initState() {
    super.initState();
    _url = ServicoSocial.instance.url(widget.path);
  }

  @override
  void didUpdateWidget(covariant FotoFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) {
      _url = ServicoSocial.instance.url(widget.path);
    }
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: AspectRatio(
      aspectRatio: 4 / 3,
      child: FutureBuilder<String>(
        future: _url,
        builder: (_, snapshot) {
          if (snapshot.hasError) {
            return const ColoredBox(
              color: StriderUI.bg,
              child: Center(
                child: Text(
                  'Foto indisponível',
                  style: TextStyle(color: Colors.white54),
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return Image.network(
            snapshot.data!,
            fit: BoxFit.cover,
            errorBuilder: (_, e, s) =>
                const Center(child: Text('Foto indisponível')),
          );
        },
      ),
    ),
  );
}

/// Miniatura esquemática estática. Recebe apenas x/y normalizados, nunca GPS.
class MiniRotaFeed extends StatelessWidget {
  const MiniRotaFeed({super.key, required this.points});
  final List points;
  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'Traçado aproximado da corrida, sem coordenadas de localização',
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 160,
        width: double.infinity,
        child: CustomPaint(
          painter: _PintorRota(points),
          child: const Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'TRAÇADO APROXIMADO',
                style: TextStyle(
                  fontSize: 9,
                  color: Colors.white54,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _PintorRota extends CustomPainter {
  _PintorRota(this.points);
  final List points;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF10191B),
    );
    final grid = Paint()
      ..color = const Color(0xFF223035)
      ..strokeWidth = 1;
    for (var x = -size.height; x < size.width; x += 36) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height * .5, size.height),
        grid,
      );
    }
    for (var y = 10.0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y - 12), grid);
    }
    final valid = points
        .whereType<Map>()
        .where((p) => p['x'] is num && p['y'] is num)
        .map(
          (p) => Offset(
            24 +
                (p['x'] as num).toDouble().clamp(0, 1) *
                    math.max(0, size.width - 48),
            18 + (p['y'] as num).toDouble().clamp(0, 1) * 106,
          ),
        )
        .toList();
    if (valid.length < 2) return;
    final path = Path()..addPolygon(valid, false);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeJoin = StrokeJoin.round
        ..color = StriderUI.green.withValues(alpha: .16),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = StriderUI.green,
    );
    canvas.drawCircle(valid.first, 4, Paint()..color = Colors.white);
    canvas.drawCircle(valid.last, 4, Paint()..color = StriderUI.cyan);
  }

  @override
  bool shouldRepaint(covariant _PintorRota oldDelegate) =>
      oldDelegate.points != points;
}

class CardCorrida extends StatefulWidget {
  const CardCorrida({
    super.key,
    required this.post,
    required this.onCurtir,
    required this.onComentarios,
  });
  final Map<String, dynamic> post;
  final Future<Map<String, dynamic>> Function(bool) onCurtir;
  final VoidCallback onComentarios;
  @override
  State<CardCorrida> createState() => _CardCorridaState();
}

class _CardCorridaState extends State<CardCorrida> {
  bool _busy = false;
  late bool _liked;
  late int _likes;
  void _read() {
    _liked = widget.post['liked'] == true;
    _likes = (widget.post['likes'] as num).toInt();
  }

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(covariant CardCorrida oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_busy) _read();
  }

  Future<void> _curtir() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await widget.onCurtir(!_liked);
      if (mounted) {
        setState(() {
          _liked = result['liked'] == true;
          _likes = (result['likes'] as num).toInt();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    return PremiumCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StriderAvatar(
                avatar: p['avatar'] as String,
                prestigio: (p['prestige'] as num?)?.toInt() ?? 0,
                frameId: p['frame'] as String?,
                radius: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p['name'] as String,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    Text(
                      '${quandoFeed(p['created_at'] as String)} · ${p['visibility'] == 'clan'
                          ? 'Clãs'
                          : p['visibility'] == 'friends'
                          ? 'Amigos'
                          : 'Comunidade'}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white54,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if ((p['caption'] as String).isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(p['caption'] as String),
          ],
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, box) => Wrap(
              spacing: 16,
              runSpacing: 12,
              children: [
                _metrica((p['km'] as num).toStringAsFixed(2), 'DISTÂNCIA · KM'),
                _metrica(
                  paceFeed(p['km'] as num, p['seconds'] as num),
                  'PACE · MIN/KM',
                ),
                _metrica(tempoFeed(p['seconds'] as num), 'TEMPO TOTAL'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (p['activity_type'] == 'cycle')
            const Text('Ciclismo · sem pontuação de corrida'),
          if (p['media'] is List) MidiasAtividade(media: p['media'] as List),
          if (p['photo_path'] != null) ...[
            FotoFeed(path: p['photo_path'] as String),
            const SizedBox(height: 12),
          ],
          if ((p['route'] as List).length >= 2)
            MiniRotaFeed(points: p['route'] as List)
          else
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Icon(Icons.lock_outline, size: 15, color: Colors.white38),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Trajeto não compartilhado ou indisponível',
                      style: TextStyle(fontSize: 11, color: Colors.white38),
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 28, color: Colors.white12),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              TextButton.icon(
                onPressed: _busy ? null : _curtir,
                icon: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutBack,
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: Icon(
                    _liked ? Icons.favorite : Icons.favorite_border,
                    key: ValueKey(_liked),
                    color: _liked ? Colors.pinkAccent : Colors.white54,
                  ),
                ),
                label: Text(
                  '$_likes ${_liked ? 'Curtido' : 'Curtir'}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              TextButton.icon(
                onPressed: widget.onComentarios,
                icon: const Icon(Icons.chat_bubble_outline, size: 20),
                label: Text(
                  '${p['comments']} Comentários',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metrica(String value, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 23),
      ),
      Text(
        label,
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 9,
          letterSpacing: .4,
        ),
      ),
    ],
  );
}
