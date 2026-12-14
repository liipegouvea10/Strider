import 'package:strider/l10n/texto_strider.dart';
import 'acoes_publicacao.dart';
import 'previa_comentario.dart';
import '../mapa/configuracao_mapbox.dart';
import '../mapa/mapa_corrida_mapbox.dart';
import '../telas/detalhes_corrida.dart';
import 'dart:math' as math;
import 'midias_atividade.dart';
import 'package:flutter/material.dart';
import '../servico_social.dart';
import 'strider_ui.dart';

String rotuloCurtidas(int total, [BuildContext? context]) => context == null
    ? '$total ${total == 1 ? 'curtida' : 'curtidas'}'
    : mensagemStrider(
        context,
        total == 1 ? '{count} curtida' : '{count} curtidas',
        {'count': total},
      );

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
                child: TextoStrider(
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
                const Center(child: TextoStrider('Foto indisponível')),
          );
        },
      ),
    ),
  );
}

/// Miniatura esquemática estática. Recebe apenas x/y normalizados, nunca GPS.
class MiniRotaFeed extends StatelessWidget {
  const MiniRotaFeed({super.key, required this.points, this.showLabel = true});
  final bool showLabel;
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
          child: showLabel
              ? const Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: TextoStrider(
                      'TRAÇADO APROXIMADO',
                      style: TextStyle(
                        fontSize: 9,
                        color: Colors.white54,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                )
              : null,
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
      Paint()..color = const Color(0xFF181818),
    );
    final grid = Paint()
      ..color = const Color(0xFF2D2D2D)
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
        ..color = StriderUI.activeText.withValues(alpha: .16),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = StriderUI.activeText,
    );
    canvas.drawCircle(valid.first, 4, Paint()..color = StriderUI.activeText);
    canvas.drawCircle(valid.last, 4, Paint()..color = StriderUI.secondary);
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
    this.onPerfil,
    this.onPerfilComentario,
    this.onCurtidas,
    this.somenteLeitura = false,
    this.onAbrir,
    this.onCompartilhar,
    this.acoesCabecalho,
    this.expandido = false,
    this.resumoNoFeed = false,
    this.carregarPercurso,
  });
  final Map<String, dynamic> post;
  final Future<Map<String, dynamic>> Function(bool) onCurtir;
  final VoidCallback onComentarios;
  final VoidCallback? onPerfil, onCurtidas;
  final ValueChanged<String>? onPerfilComentario;
  final bool somenteLeitura;
  final bool expandido;
  final bool resumoNoFeed;
  final Future<Map<String, dynamic>> Function()? carregarPercurso;
  final VoidCallback? onAbrir, onCompartilhar;
  final Widget? acoesCabecalho;
  @override
  State<CardCorrida> createState() => _CardCorridaState();
}

class _CardCorridaState extends State<CardCorrida> {
  bool _busy = false;
  bool _mostrarCorrida = false;
  Future<Map<String, dynamic>?>? _detalhesPercurso;

  void _abrir() {
    final abrir = widget.onAbrir;
    if (abrir != null) {
      abrir();
    } else {
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => DetalhesCorrida(widget.post)),
      );
    }
  }

  void _carregarPercurso() {
    final carregar = widget.carregarPercurso;
    if (carregar != null) {
      _detalhesPercurso = Future<Map<String, dynamic>?>.sync(
        carregar,
      ).onError((_, _) => null);
    }
  }

  void _alternarResumo() {
    setState(() {
      _mostrarCorrida = !_mostrarCorrida;
      _detalhesPercurso = null;
      if (_mostrarCorrida &&
          (widget.post['route'] as List? ?? []).length >= 2) {
        _carregarPercurso();
      }
    });
  }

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
    final route = widget.post['route'] as List? ?? const [];
    if (oldWidget.post['id'] != widget.post['id'] || route.length < 2) {
      _detalhesPercurso = null;
      if (oldWidget.post['id'] != widget.post['id']) _mostrarCorrida = false;
    }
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
    final resumir = widget.resumoNoFeed && p['post_type'] != 'social';
    final media = p['media'] as List? ?? const [];
    final fotoLegada = p['photo_path'] as String?;
    final bucket = p['media_bucket'] as String? ?? 'strider-activities';
    return PremiumCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: widget.onPerfil,
            child: Row(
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
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: StriderUI.font,
                          fontFeatures: [FontFeature.tabularFigures()],
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${quandoFeed(p['created_at'] as String)} · ${p['visibility'] == 'clan'
                            ? 'Clãs'
                            : p['visibility'] == 'friends'
                            ? 'Conexões mútuas'
                            : 'Comunidade'}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.acoesCabecalho != null) widget.acoesCabecalho!,
              ],
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: resumir ? null : _abrir,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if ((p['caption'] as String? ?? '').isNotEmpty)
                  InkWell(
                    onTap: resumir ? _abrir : null,
                    child: Text(
                      p['caption'] as String,
                      maxLines: widget.expandido ? null : 4,
                      overflow: widget.expandido ? null : TextOverflow.ellipsis,
                    ),
                  ),
                if (resumir) ...[
                  const SizedBox(height: 14),
                  if (media.isNotEmpty || fotoLegada != null) ...[
                    MidiasAtividade(
                      media: media,
                      bucket: bucket,
                      compacta: true,
                      onAbrir: _abrir,
                      fotoAdicional: fotoLegada == null
                          ? null
                          : FotoFeed(path: fotoLegada),
                    ),
                    const SizedBox(height: 12),
                  ],
                  _resumoCorrida(p),
                ] else if (p['post_type'] != 'social') ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      _metrica(
                        (p['km'] as num).toStringAsFixed(2),
                        'DISTÂNCIA · KM',
                      ),
                      _metrica(
                        paceFeed(p['km'] as num, p['seconds'] as num),
                        'PACE · MIN/KM',
                      ),
                      _metrica(tempoFeed(p['seconds'] as num), 'TEMPO TOTAL'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if ((p['route'] as List? ?? []).length >= 2)
                    MiniRotaFeed(points: p['route'] as List)
                  else
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: TextoStrider(
                        'Trajeto não compartilhado ou indisponível',
                        style: TextStyle(fontSize: 11, color: Colors.white38),
                      ),
                    ),
                  TextButton.icon(
                    onPressed:
                        widget.onAbrir ??
                        () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => DetalhesCorrida(p),
                          ),
                        ),
                    icon: const Icon(Icons.insights_outlined, size: 17),
                    label: const TextoStrider('Detalhes da atividade'),
                  ),
                ],
                if (!resumir && p['media'] is List)
                  MidiasAtividade(
                    media: media,
                    bucket: bucket,
                    expandida: widget.expandido,
                    onAbrir: widget.onAbrir,
                  ),
                if (!resumir && fotoLegada != null) FotoFeed(path: fotoLegada),
              ],
            ),
          ),
          if (!widget.somenteLeitura &&
              (p['comments_preview'] as List? ?? []).isNotEmpty)
            PreviaComentario(
              comentario: Map<String, dynamic>.from(
                (p['comments_preview'] as List).first as Map,
              ),
              onTap: widget.onComentarios,
              onPerfil: widget.onPerfilComentario,
            ),
          if (!widget.somenteLeitura) ...[
            const Divider(height: 28, color: Colors.white12),
            AcoesPublicacao(
              curtido: _liked,
              curtidas: rotuloCurtidas(_likes, context),
              comentarios: mensagemStrider(context, '{count} Comentários', {
                'count': p['comments'] ?? 0,
              }),
              onCurtir: _busy ? null : _curtir,
              onCurtidas: widget.onCurtidas,
              onComentarios: widget.onComentarios,
              onCompartilhar: widget.onCompartilhar,
            ),
          ],
        ],
      ),
    );
  }

  Widget _resumoCorrida(Map<String, dynamic> p) {
    final dados = p['atividade'] as Map? ?? p;
    final parciais = (dados['splits'] as List? ?? []).whereType<Map>().toList();
    final elevacoes = parciais
        .map((parcial) => parcial['e'])
        .whereType<num>()
        .where((valor) => valor.isFinite)
        .toList();
    final elevacao = elevacoes.fold<num>(
      0,
      (total, valor) => total + math.max(0, valor),
    );
    final kcal = dados['kcal'];
    final resumo = [
      ('${(p['km'] as num).toStringAsFixed(2)} km', 'DISTÂNCIA'),
      ('${paceFeed(p['km'] as num, p['seconds'] as num)} /km', 'RITMO MÉDIO'),
      (tempoFeed(p['seconds'] as num), 'TEMPO'),
    ];
    final detalhes = [
      (kcal is num && kcal.isFinite ? '${kcal.round()} kcal' : '—', 'Calorias'),
      (elevacoes.isEmpty ? '—' : '+${elevacao.round()} m', 'Elevação'),
      (parciais.isEmpty ? '—' : '${parciais.length}', 'Parciais'),
    ];

    return Material(
      color: StriderUI.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(
          color: _mostrarCorrida ? StriderUI.outline : StriderUI.divider,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: _alternarResumo,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _linhaMetricas(resumo),
              ),
            ),
            if (_mostrarCorrida) ...[
              const Divider(height: 16, color: Colors.white12),
              _linhaMetricas(detalhes),
              const SizedBox(height: 12),
              TextoStrider(
                'Percurso',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              _percursoExpandido(p),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _abrir,
                  icon: const Icon(Icons.insights_outlined, size: 18),
                  label: const TextoStrider('Abrir análise completa'),
                ),
              ),
            ],
            TextButton.icon(
              onPressed: _alternarResumo,
              iconAlignment: IconAlignment.end,
              icon: Icon(
                _mostrarCorrida ? Icons.expand_less : Icons.expand_more,
                size: 20,
              ),
              label: Text(
                _mostrarCorrida
                    ? 'Recolher detalhes'
                    : 'Ver detalhes da corrida',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linhaMetricas(List<(String, String)> dados) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (value, label) in dados)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: _metrica(value, label),
          ),
        ),
    ],
  );

  Widget _percursoExpandido(Map<String, dynamic> p) {
    const indisponivel = TextoStrider(
      'Trajeto não compartilhado ou indisponível',
      style: TextStyle(color: Colors.white60, fontSize: 12),
    );

    Widget mostrar(Map<String, dynamic> dados) {
      final pontos = coordenadasRotaMapbox(dados['rota']);
      final tracado = dados['route'] as List? ?? const [];
      if (pontos.length >= 2 && ConfiguracaoMapbox.configurado) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 200,
            child: MapaCorridaMapbox(
              posicao: pontos.first,
              rota: pontos,
              preview: true,
              inclinacaoPrevia: 45,
              fallbackPrevia: tracado.length >= 2
                  ? MiniRotaFeed(points: tracado)
                  : null,
            ),
          ),
        );
      }

      return tracado.length >= 2 ? MiniRotaFeed(points: tracado) : indisponivel;
    }

    if (_detalhesPercurso == null) {
      return widget.carregarPercurso == null ? mostrar(p) : indisponivel;
    }
    return FutureBuilder<Map<String, dynamic>?>(
      future: _detalhesPercurso,
      builder: (_, resultado) {
        if (resultado.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        final dados = resultado.data;
        if (dados == null) {
          return Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(_carregarPercurso),
              icon: const Icon(Icons.refresh, size: 18),
              label: const TextoStrider('Tentar carregar o percurso novamente'),
            ),
          );
        }
        return mostrar(dados);
      },
    );
  }

  Widget _metrica(String value, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          value,
          maxLines: 1,
          softWrap: false,
          style: StriderUI.metricaCorrida.copyWith(fontSize: 20),
        ),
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
