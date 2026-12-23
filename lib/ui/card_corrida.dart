import 'package:strider/modelos/modalidade_atividade.dart';
import '../modelos/recordes_pessoais.dart';

import 'package:strider/l10n/texto_strider.dart';
import 'acoes_publicacao.dart';
import 'previa_comentario.dart';
import '../telas/detalhes_corrida.dart';
import 'dart:math' as math;
import 'midias_atividade.dart';
import 'mapa_publicacao_feed.dart';
import '../mapa/trechos_percurso.dart';
import '../mapa/mapa_corrida_mapbox.dart' show coordenadasRotaMapbox;
import '../mapa/marcadores_percurso.dart';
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
    label:
        'Traçado aproximado da corrida com início e fim do trecho visível, sem coordenadas de localização',
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 160,
        width: double.infinity,
        child: CustomPaint(
          painter: _PintorRota(points, rotular: showLabel),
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
  _PintorRota(this.points, {required this.rotular});
  final List points;
  final bool rotular;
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
    final margemX = rotular ? 42.0 : 22.0;
    final margemY = rotular ? 32.0 : 18.0;
    final valid = points
        .whereType<Map>()
        .where((p) => p['x'] is num && p['y'] is num)
        .map(
          (p) => (
            p[chaveInicioTrecho] == 1,
            Offset(
              margemX +
                  (p['x'] as num).toDouble().clamp(0, 1) *
                      math.max(0, size.width - margemX * 2),
              margemY +
                  (p['y'] as num).toDouble().clamp(0, 1) *
                      math.max(0, size.height - margemY - (rotular ? 54 : 18)),
            ),
          ),
        )
        .toList();
    if (valid.length < 2) return;
    final path = Path();
    for (final (i, (inicio, p)) in valid.indexed) {
      if (i == 0 || inicio) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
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
    if ((valid.first.$2 - valid.last.$2).distance < 16) {
      desenharMarcadorPercurso(
        canvas,
        valid.first.$2,
        MarcadorPercurso.largadaEChegada,
        rotular: rotular,
        trechoVisivel: true,
      );
    } else {
      desenharMarcadorPercurso(
        canvas,
        valid.first.$2,
        MarcadorPercurso.largada,
        rotular: rotular,
        trechoVisivel: true,
      );
      desenharMarcadorPercurso(
        canvas,
        valid.last.$2,
        MarcadorPercurso.chegada,
        rotular: rotular,
        trechoVisivel: true,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PintorRota oldDelegate) =>
      oldDelegate.points != points || oldDelegate.rotular != rotular;
}

class CardCorrida extends StatefulWidget {
  const CardCorrida({
    super.key,
    required this.post,
    this.onCurtir,
    this.onComentarios,
    this.subtitulo,
    this.onPerfil,
    this.onPerfilComentario,
    this.onCurtidas,
    this.somenteLeitura = false,
    this.onAbrir,
    this.onAbrirAnexo,
    this.onCompartilhar,
    this.acoesCabecalho,
    this.expandido = false,
    this.resumoNoFeed = false,
  }) : assert(somenteLeitura || (onCurtir != null && onComentarios != null));
  final Map<String, dynamic> post;
  final Future<Map<String, dynamic>> Function(bool)? onCurtir;
  final VoidCallback? onComentarios;
  final String? subtitulo;
  final VoidCallback? onPerfil, onCurtidas;
  final ValueChanged<String>? onPerfilComentario;
  final bool somenteLeitura;
  final ValueChanged<int>? onAbrirAnexo;
  final bool expandido;
  final bool resumoNoFeed;
  final VoidCallback? onAbrir, onCompartilhar;
  final Widget? acoesCabecalho;
  @override
  State<CardCorrida> createState() => _CardCorridaState();
}

class _CardCorridaState extends State<CardCorrida> {
  bool _busy = false;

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

  late bool _liked;
  late int _likes;
  void _read() {
    _liked = widget.post['liked'] == true;
    _likes = (widget.post['likes'] as num?)?.toInt() ?? 0;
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
    final curtir = widget.onCurtir;
    if (_busy || curtir == null) return;
    setState(() => _busy = true);
    try {
      final result = await curtir(!_liked);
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
    final comentar = widget.somenteLeitura ? null : widget.onComentarios;
    final modalidade = ModalidadeAtividade.doRegistro(p);
    final resumir = widget.resumoNoFeed && p['post_type'] != 'social';
    final recordes = EsforcoRp.ler(p['personal_records']);
    final media = p['media'] as List? ?? const [];
    final fotoLegada = p['photo_path'] as String?;
    final pontos = p['route'] as List? ?? const [];
    final temMidia = media.isNotEmpty || fotoLegada != null;
    final rotaFeed = resumir ? coordenadasRotaMapbox(p['feed_map']) : null;
    final temMapa = rotaFeed != null && rotaFeed.length >= 2;
    final abrirMapa = widget.onAbrirAnexo == null
        ? _abrir
        : () => widget.onAbrirAnexo!(-1);
    final bucket = p['media_bucket'] as String? ?? 'strider-activities';
    final conteudo = InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: widget.resumoNoFeed ? _abrir : null,
      child: Padding(
        padding: widget.resumoNoFeed
            ? const EdgeInsets.fromLTRB(4, 18, 4, 10)
            : const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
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
                                widget.subtitulo ??
                                    '${quandoFeed(p['created_at'] as String)} · ${p['visibility'] == 'clan'
                                        ? 'Clãs'
                                        : p['visibility'] == 'friends'
                                        ? 'Conexões mútuas'
                                        : 'Comunidade'}${modalidade.pontuaCorrida ? '' : ' · ${mensagemStrider(context, modalidade.nome)}'}',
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
                  ),
                ),
                if (widget.acoesCabecalho != null) ...[
                  const SizedBox(width: 6),
                  widget.acoesCabecalho!,
                ],
              ],
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: widget.resumoNoFeed ? null : _abrir,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if ((p['caption'] as String? ?? '').isNotEmpty)
                    Text(
                      p['caption'] as String,
                      style: resumir
                          ? Theme.of(
                              context,
                            ).textTheme.titleMedium?.copyWith(fontSize: 17)
                          : null,
                      maxLines: widget.expandido ? null : 4,
                      overflow: widget.expandido ? null : TextOverflow.ellipsis,
                    ),
                  if (recordes.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _abrir,
                        icon: const Icon(
                          Icons.military_tech_outlined,
                          size: 18,
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFF4CD79),
                        ),
                        label: recordes.length == 1
                            ? Text(
                                [
                                  'RP',
                                  distanciaRp(recordes.single.metros),
                                  tempoRp(recordes.single.ms),
                                ].join(' · '),
                              )
                            : Text('${recordes.length} RPs'),
                      ),
                    ),
                  if (resumir) ...[
                    const SizedBox(height: 14),
                    _resumoCorrida(p),
                    if (temMapa) ...[
                      const SizedBox(height: 14),
                      MapaPublicacaoFeed(
                        rota: rotaFeed,
                        onAbrir: abrirMapa,
                        fallback: pontos.length >= 2
                            ? MiniRotaFeed(points: pontos)
                            : null,
                      ),
                    ],
                    if (!temMapa && !temMidia && pontos.length >= 2) ...[
                      const SizedBox(height: 14),
                      InkWell(
                        onTap: abrirMapa,
                        borderRadius: BorderRadius.circular(16),
                        child: MiniRotaFeed(points: pontos),
                      ),
                    ],
                    if (temMidia) ...[
                      SizedBox(height: temMapa ? 8 : 14),
                      Row(
                        children: [
                          if (!temMapa && pontos.length >= 2) ...[
                            Expanded(
                              child: InkWell(
                                onTap: abrirMapa,
                                child: MiniRotaFeed(
                                  points: pontos,
                                  showLabel: false,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: MidiasAtividade(
                              onAbrirAnexo: widget.onAbrirAnexo,
                              media: media,
                              bucket: bucket,
                              compacta: true,
                              onAbrir: _abrir,
                              fotoAdicional: fotoLegada == null
                                  ? null
                                  : FotoFeed(path: fotoLegada),
                            ),
                          ),
                        ],
                      ),
                    ],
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
                          modalidade.usaVelocidade
                              ? _ritmoAtividade(p, modalidade)
                              : paceFeed(p['km'] as num, p['seconds'] as num),
                          modalidade.usaVelocidade
                              ? 'VELOCIDADE MÉDIA'
                              : 'PACE · MIN/KM',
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
                  if (!resumir && fotoLegada != null)
                    FotoFeed(path: fotoLegada),
                ],
              ),
            ),
            if (comentar != null &&
                (p['comments_preview'] as List? ?? []).isNotEmpty)
              PreviaComentario(
                comentario: Map<String, dynamic>.from(
                  (p['comments_preview'] as List).first as Map,
                ),
                onTap: comentar,
                onPerfil: widget.onPerfilComentario,
                semMoldura: widget.resumoNoFeed,
              ),
            if (comentar != null) ...[
              if (widget.resumoNoFeed)
                const SizedBox(height: 12)
              else
                const Divider(height: 28, color: Colors.white12),
              AcoesPublicacao(
                curtido: _liked,
                curtidas: rotuloCurtidas(_likes, context),
                comentarios: mensagemStrider(context, '{count} Comentários', {
                  'count': p['comments'] ?? 0,
                }),
                onCurtir: _busy ? null : _curtir,
                onCurtidas: widget.onCurtidas,
                onComentarios: comentar,
                onCompartilhar: widget.onCompartilhar,
              ),
            ],
          ],
        ),
      ),
    );
    return widget.resumoNoFeed
        ? Material(type: MaterialType.transparency, child: conteudo)
        : PremiumCard(padding: EdgeInsets.zero, child: conteudo);
  }

  String _ritmoAtividade(
    Map<String, dynamic> p,
    ModalidadeAtividade modalidade,
  ) {
    final km = p['km'] as num;
    final segundos = p['seconds'] as num;
    final movimento = ModalidadeAtividade.segundosEmMovimento(p, segundos);
    return modalidade.usaVelocidade
        ? modalidade.ritmoOuVelocidade(km, movimento)
        : '${paceFeed(km, movimento)} /km';
  }

  Widget _resumoCorrida(Map<String, dynamic> p) {
    final modalidade = ModalidadeAtividade.doRegistro(p);
    final resumo = [
      ('${(p['km'] as num).toStringAsFixed(2)} km', 'DISTÂNCIA'),
      (
        _ritmoAtividade(p, modalidade),
        modalidade.usaVelocidade ? 'VELOCIDADE MÉDIA' : 'RITMO MÉDIO',
      ),
      (tempoFeed(p['seconds'] as num), 'TEMPO'),
    ];
    return LayoutBuilder(
      builder: (context, caixa) {
        const espaco = 12.0;
        final minimo = MediaQuery.textScalerOf(context).scale(92);
        final colunas = ((caixa.maxWidth + espaco) / (minimo + espaco))
            .floor()
            .clamp(1, resumo.length);
        final largura = (caixa.maxWidth - espaco * (colunas - 1)) / colunas;
        return Wrap(
          spacing: espaco,
          runSpacing: espaco,
          children: [
            for (final (valor, rotulo) in resumo)
              SizedBox(
                width: largura,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextoStrider(
                      rotulo,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      valor,
                      style: StriderUI.metricaCorrida.copyWith(fontSize: 17),
                    ),
                  ],
                ),
              ),
          ],
        );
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
