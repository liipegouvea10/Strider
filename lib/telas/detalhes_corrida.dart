import 'package:strider/modelos/modalidade_atividade.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import '../modelos/recordes_pessoais.dart';

import 'package:strider/l10n/texto_strider.dart';
import '../ui/conquistas_periodo.dart';
import '../compartilhamento/tela_compartilhar_atividade.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../mapa/configuracao_mapbox.dart';
import '../mapa/mapa_corrida_mapbox.dart';
import '../ui/card_corrida.dart';
import '../ui/strider_ui.dart';
import '../ui/galeria_corrida.dart';

class DetalhesCorrida extends StatelessWidget {
  const DetalhesCorrida(
    this.r, {
    super.key,
    this.conquistas = const [],
    this.recordesLocais = const [],
    this.conquistasFuturas,
    this.onConquistasExibidas,
    this.onPublicar,
    this.mapaEmPerspectiva = false,
    this.paginaInicial = 0,
  });
  final VoidCallback? onPublicar;
  final int paginaInicial;
  final bool mapaEmPerspectiva;
  final List<Map<String, dynamic>> conquistas;
  final List<RecordeAtingido> recordesLocais;
  final Future<List<Map<String, dynamic>>>? conquistasFuturas;
  final ValueChanged<List<Map<String, dynamic>>>? onConquistasExibidas;
  final Map<String, dynamic> r;
  String ritmo(num s) {
    final n = s.round();
    return '${n ~/ 60}:${(n % 60).toString().padLeft(2, '0')}';
  }

  void _compartilhar(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => TelaCompartilharAtividade(atividade: r),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final a = r['atividade'] as Map? ?? r,
        km = (r['distanciaKm'] ?? r['km'] ?? 0) as num,
        seg = (r['segundosTotais'] ?? r['seconds'] ?? 0) as num;
    final modalidade = ModalidadeAtividade.doRegistro(r);
    final movimento = ModalidadeAtividade.segundosEmMovimento(r, seg);
    final unidade = modalidade.usaVelocidade ? 'km/h' : '/km';
    String formatarParcial(num segundosPorKm) => modalidade.usaVelocidade
        ? (segundosPorKm > 0 ? (3600 / segundosPorKm).toStringAsFixed(1) : '—')
        : ritmo(segundosPorKm);
    final linhas = (a['splits'] as List? ?? [])
        .whereType<Map>()
        .where(
          (l) =>
              l['m'] is num &&
              l['s'] is num &&
              (l['m'] as num).isFinite &&
              (l['s'] as num).isFinite &&
              l['m'] > 0 &&
              l['s'] > 0,
        )
        .toList();
    final serie = (a['pace_series'] as List? ?? [])
        .whereType<num>()
        .where((v) => v > 0 && v.isFinite)
        .toList();
    final rota = coordenadasRotaMapbox(r['rota']);
    final tracado = r['route'] as List? ?? const [];
    final records = [
      for (final rp in recordesLocais)
        (rp.marca, rp.anteriorMs as int?, _trechoRp(rota, rp.marca)),
      for (final m in (r['personal_records'] as List? ?? []).whereType<Map>())
        if (EsforcoRp.ler([m]).firstOrNull case final marca?)
          (
            marca,
            (m['previous_ms'] as num?)?.toInt(),
            coordenadasRotaMapbox(m['section']),
          ),
    ];
    final mapaComReproducao =
        rota.length >= 2 && ConfiguracaoMapbox.configurado;
    final distanciaParcial = NumberFormat(
      '0.##',
      Localizations.localeOf(context).toString(),
    );
    final kcal = a['kcal'] ?? r['kcal'];
    final elevacoes = linhas
        .map((l) => l['e'])
        .whereType<num>()
        .where((v) => v.isFinite)
        .toList();
    final likes = r['likes'];
    final titulo = [
      a['title'],
      r['caption'],
      modalidade.pontuaCorrida ? 'Minha corrida' : modalidade.nome,
    ].whereType<String>().firstWhere((texto) => texto.trim().isNotEmpty);
    final metrics = <(IconData, String, String)>[
      (modalidade.icone, 'Distância', '${km.toStringAsFixed(2)} km'),
      (
        Icons.timer_outlined,
        'Tempo',
        seg >= 3600
            ? '${seg ~/ 3600}h ${(seg.toInt() % 3600) ~/ 60}min ${seg.toInt() % 60}s'
            : tempoFeed(seg.toInt()),
      ),
      (
        Icons.speed_outlined,
        modalidade.tituloFrequencia,
        modalidade.ritmoOuVelocidade(km, movimento),
      ),
      if (modalidade.usaVelocidade)
        (
          Icons.timer_outlined,
          'Tempo em movimento',
          a['moving_seconds'] is num ? tempoFeed(movimento) : '—',
        )
      else
        (
          Icons.local_fire_department_outlined,
          'Calorias',
          kcal is num && kcal.isFinite ? '${kcal.round()} kcal' : '—',
        ),
      (
        Icons.landscape_outlined,
        'Elevação',
        elevacoes.isEmpty
            ? '—'
            : '${elevacoes.fold<num>(0, (s, v) => s + (v > 0 ? v : 0)).round()} m',
      ),
      (
        Icons.flag_outlined,
        'Parciais',
        linhas.isEmpty ? '—' : '${linhas.length}',
      ),
    ];
    final anexos = (a['media'] ?? r['media']) as List? ?? const [];
    final arquivos = [
      if (r['photo_path'] case final String path when path.isNotEmpty)
        (anexo: <dynamic, dynamic>{'storage': path}, bucket: 'strider-media'),
      for (final m in anexos.whereType<Map>())
        if (m['path'] is String || m['storage'] is String)
          (
            anexo: m,
            bucket: r['media_bucket'] as String? ?? 'strider-activities',
          ),
    ];
    final temPercurso = rota.isNotEmpty || tracado.isNotEmpty;
    final somentePercurso = arquivos.isEmpty && temPercurso;
    final abrirNoMapa =
        somentePercurso && paginaInicial < 0 && mapaComReproducao;
    final mapaAvulso = somentePercurso
        ? PremiumCard(
            padding: EdgeInsets.zero,
            accent: const Color(0xFF696969),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!mapaComReproducao)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: _Legenda('TRAÇADO APROXIMADO'),
                    ),
                  if (mapaComReproducao)
                    MapaCorridaMapbox(
                      posicao: rota.first,
                      rota: rota,
                      preview: true,
                      inclinacaoPrevia: mapaEmPerspectiva ? 45 : 0,
                      tituloReproducao: 'PERCURSO · MAPBOX',
                      fallbackPrevia: mapaEmPerspectiva && tracado.length >= 2
                          ? MiniRotaFeed(points: tracado)
                          : null,
                    )
                  else if (rota.isNotEmpty &&
                      (!mapaEmPerspectiva ||
                          ConfiguracaoMapbox.configurado ||
                          tracado.length < 2))
                    SizedBox(
                      height: 200,
                      child: MapaCorridaMapbox(
                        posicao: rota.first,
                        rota: rota,
                        preview: true,
                        inclinacaoPrevia: mapaEmPerspectiva ? 45 : 0,
                        fallbackPrevia: mapaEmPerspectiva && tracado.length >= 2
                            ? MiniRotaFeed(points: tracado)
                            : null,
                      ),
                    )
                  else
                    MiniRotaFeed(points: tracado, showLabel: false),
                ],
              ),
            ),
          )
        : null;
    final detalhes = <Widget>[
      if (abrirNoMapa) ...[mapaAvulso!, const SizedBox(height: 18)],
      if (r['name'] case final String nome when nome.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              StriderAvatar(
                avatar: r['avatar'] as String? ?? '🏃',
                prestigio: (r['prestige'] as num?)?.toInt() ?? 0,
                frameId: r['frame'] as String?,
                radius: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  nome,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ),
      Text(
        titulo,
        key: const ValueKey('titulo-atividade'),
        textAlign: r['name'] == null ? TextAlign.center : TextAlign.start,
        style: Theme.of(
          context,
        ).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800),
      ),
      if (likes is num)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            rotuloCurtidas(likes.toInt(), context),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
      const SizedBox(height: 20),
      PremiumCard(
        padding: const EdgeInsets.all(14),
        accent: const Color(0xFF696969),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Legenda(mapaEmPerspectiva ? 'DESEMPENHO' : 'SEU DESEMPENHO'),
            const SizedBox(height: 12),
            for (var row = 0; row < 2; row++) ...[
              if (row > 0) const Divider(height: 1, color: Colors.white12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var column = 0; column < 3; column++) ...[
                      if (column > 0)
                        const VerticalDivider(width: 1, color: Colors.white12),
                      Expanded(child: _Metrica(metrics[row * 3 + column])),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      if (records.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: PremiumCard(
            borderColor: Colors.transparent,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const TextoStrider('Recordes pessoais'),
                for (final (marca, anterior, trecho) in records)
                  ExpansionTile(
                    initiallyExpanded:
                        records.length == 1 && trecho.length >= 2,
                    tilePadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.military_tech_outlined,
                      color: Color(0xFFF4CD79),
                    ),
                    title: Text(
                      [
                        distanciaRp(marca.metros),
                        tempoRp(marca.ms),
                      ].join(' · '),
                    ),
                    subtitle: anterior == null
                        ? null
                        : Text(
                            mensagemStrider(
                              context,
                              'Anterior {time} · Melhora {gain}',
                              {
                                'time': tempoRp(anterior),
                                'gain': tempoRp(anterior - marca.ms),
                              },
                            ),
                          ),
                    children: [
                      if (trecho.length >= 2 && ConfiguracaoMapbox.configurado)
                        SizedBox(
                          height: 170,
                          child: MapaCorridaMapbox(
                            posicao: trecho.first,
                            rota: trecho,
                            preview: true,
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(ritmoRp(marca)),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      if (r['device_source'] is Map &&
          r['device_source']['kind'] == 'paired_watch')
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Chip(
              avatar: Icon(Icons.watch_outlined, size: 16),
              label: TextoStrider('Strider Watch · dispositivo vinculado'),
            ),
          ),
        ),
      if (conquistasFuturas != null)
        ConquistasResultado(
          futuro: conquistasFuturas!,
          onExibidas: onConquistasExibidas,
        ),
      if (conquistas.isNotEmpty) DestaquesConquistas(items: conquistas),
      if (somentePercurso && !abrirNoMapa) ...[
        const SizedBox(height: 16),
        mapaAvulso!,
      ] else if (!temPercurso && mapaEmPerspectiva) ...[
        const SizedBox(height: 16),
        const TextoStrider(
          'Trajeto não compartilhado ou indisponível',
          style: TextStyle(color: Colors.white60),
        ),
      ],

      const SizedBox(height: 16),
      PremiumCard(
        accent: const Color(0xFF696969),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextoStrider(
              'Parciais',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            if (linhas.isEmpty)
              const TextoStrider('Esta atividade não tem parciais registradas.')
            else
              LayoutBuilder(
                builder: (context, box) {
                  final width = math.max(
                    box.maxWidth,
                    MediaQuery.textScalerOf(context).scale(250),
                  );
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: width,
                      child: Column(
                        children: [
                          _LinhaParcial(
                            km: 'Distância',
                            tempo: 'Tempo',
                            ritmo: modalidade.usaVelocidade
                                ? 'Vel. km/h'
                                : 'Ritmo /km',
                            elevacao: 'Elev.',
                            header: true,
                          ),
                          for (final l in linhas)
                            _LinhaParcial(
                              km: '${distanciaParcial.format(l['m'] / 1000)} km',
                              tempo: tempoFeed(l['s']),
                              ritmo: formatarParcial(l['s'] * 1000 / l['m']),
                              elevacao:
                                  l['e'] is num && (l['e'] as num).isFinite
                                  ? '${l['e'].round()} m'
                                  : '—',
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      PremiumCard(
        accent: const Color(0xFF696969),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextoStrider(
              modalidade.usaVelocidade ? 'Velocidade' : 'Ritmo',
              key: const ValueKey('grafico-ritmo-titulo'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            if (serie.isEmpty)
              TextoStrider(
                modalidade.usaVelocidade
                    ? 'Sem amostras de velocidade.'
                    : 'Sem amostras de ritmo.',
              )
            else
              _GraficoRitmo(
                serie: serie,
                ritmo: formatarParcial,
                unidade: unidade,
                media: km > 0 && movimento > 0 ? movimento / km : null,
              ),
          ],
        ),
      ),
      if ((a['private_notes'] ?? '').toString().isNotEmpty) ...[
        const SizedBox(height: 16),
        PremiumCard(child: Text(a['private_notes'])),
      ],
    ];
    return Scaffold(
      extendBodyBehindAppBar: arquivos.isNotEmpty,
      appBar: AppBar(
        backgroundColor: arquivos.isEmpty ? null : Colors.transparent,
        flexibleSpace: arquivos.isEmpty
            ? null
            : const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black87,
                      Colors.black54,
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
        title: const TextoStrider('Detalhes da atividade'),
        actions: [
          if (onPublicar != null)
            IconButton(
              tooltip: mensagemStrider(context, 'Publicação no Feed'),
              onPressed: onPublicar,
              icon: const Icon(Icons.post_add),
            ),
          IconButton(
            tooltip: 'Compartilhar corrida',
            onPressed: () => _compartilhar(context),
            icon: const Icon(Icons.ios_share_rounded, color: StriderUI.primary),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: arquivos.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: detalhes,
            )
          : GaleriaCorrida(
              arquivos: arquivos,
              paginaInicial: paginaInicial < 0 && temPercurso
                  ? arquivos.length
                  : paginaInicial.clamp(0, arquivos.length - 1),
              detalhes: detalhes,
              miniaturaRota: tracado.length < 2
                  ? null
                  : FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: 200,
                        height: 160,
                        child: MiniRotaFeed(points: tracado, showLabel: false),
                      ),
                    ),
              percurso: !temPercurso
                  ? null
                  : rota.isNotEmpty &&
                        (ConfiguracaoMapbox.configurado || tracado.isEmpty)
                  ? MapaCorridaMapbox(
                      posicao: rota.first,
                      rota: rota,
                      preview: true,
                      inclinacaoPrevia: mapaEmPerspectiva ? 45 : 0,
                      preencherAltura: true,
                      tituloReproducao: mapaComReproducao
                          ? 'PERCURSO · MAPBOX'
                          : null,
                      fallbackPrevia: tracado.length >= 2
                          ? MiniRotaFeed(points: tracado)
                          : null,
                    )
                  : MiniRotaFeed(points: tracado),
            ),
    );
  }
}

class _Legenda extends StatelessWidget {
  const _Legenda(this.texto);
  final String texto;
  @override
  Widget build(BuildContext context) => TextoStrider(
    texto,
    style: Theme.of(
      context,
    ).textTheme.labelMedium?.copyWith(color: Colors.white54, letterSpacing: .8),
  );
}

class _Metrica extends StatelessWidget {
  const _Metrica(this.item);
  final (IconData, String, String) item;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 12),
    child: Semantics(
      label: '${item.$2}: ${item.$3}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(item.$1, size: 14, color: StriderUI.activeText),
              const SizedBox(width: 4),
              Expanded(
                child: TextoStrider(
                  item.$2,
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: Colors.white60),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              item.$3,
              maxLines: 1,
              softWrap: false,
              style: StriderUI.metricaCorrida,
            ),
          ),
        ],
      ),
    ),
  );
}

class _LinhaParcial extends StatelessWidget {
  const _LinhaParcial({
    required this.km,
    required this.tempo,
    required this.ritmo,
    required this.elevacao,
    this.header = false,
  });

  final String km, tempo, ritmo, elevacao;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final style = header
        ? Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: Colors.white70)
        : StriderUI.metricaCorrida.copyWith(fontSize: 13);
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.white12)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            for (final (valor, flex) in [
              (km, 4),
              (tempo, 4),
              (ritmo, 4),
              (elevacao, 3),
            ])
              Expanded(
                flex: flex,
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: TextoStrider(valor, style: style),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GraficoRitmo extends StatefulWidget {
  const _GraficoRitmo({
    required this.serie,
    required this.ritmo,
    required this.unidade,
    this.media,
  });
  final String unidade;

  final List<num> serie;
  final String Function(num) ritmo;
  final double? media;

  @override
  State<_GraficoRitmo> createState() => _GraficoRitmoState();
}

class _GraficoRitmoState extends State<_GraficoRitmo> {
  int? _amostra;

  @override
  void didUpdateWidget(covariant _GraficoRitmo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_amostra != null && _amostra! >= widget.serie.length) _amostra = null;
  }

  @override
  Widget build(BuildContext context) {
    final serie = widget.serie;
    final amostra = _amostra;
    final paces = [...serie, ?widget.media];
    final min = math.max(0, (paces.reduce(math.min) / 30).floor() * 30 - 30);
    final max = (paces.reduce(math.max) / 30).ceil() * 30 + 30;
    final rotulo = Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: Colors.white70);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.media case final media?)
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const SizedBox(width: 16, child: Divider(color: Colors.white54)),
              TextoStrider('Média da corrida', style: rotulo),
              Text(
                '${widget.ritmo(media)} ${widget.unidade}',
                style: StriderUI.metricaCorrida.copyWith(fontSize: 14),
              ),
            ],
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            SizedBox(
              height: 146,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(widget.ritmo(min), style: rotulo),
                  Text(widget.ritmo((min + max) / 2), style: rotulo),
                  Text(widget.ritmo(max), style: rotulo),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  void selecionar(double x) {
                    if (box.maxWidth <= 0) return;
                    final index =
                        (x.clamp(0, box.maxWidth) /
                                box.maxWidth *
                                (serie.length - 1))
                            .round();
                    if (_amostra != index) setState(() => _amostra = index);
                  }

                  return GestureDetector(
                    key: const ValueKey('grafico-ritmo-interativo'),
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (event) => selecionar(event.localPosition.dx),
                    onHorizontalDragUpdate: (event) =>
                        selecionar(event.localPosition.dx),
                    child: RepaintBoundary(
                      child: SizedBox(
                        height: 132,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: _AreaRitmo(
                            serie,
                            min,
                            max,
                            widget.media,
                            amostra,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextoStrider('Início', style: rotulo),
            if (amostra != null)
              Text(
                '${widget.ritmo(serie[amostra])} ${widget.unidade}',
                style: StriderUI.metricaCorrida.copyWith(
                  fontSize: 14,
                  color: StriderUI.activeText,
                ),
              ),
            TextoStrider('Fim', style: rotulo),
          ],
        ),
      ],
    );
  }
}

class _AreaRitmo extends CustomPainter {
  const _AreaRitmo(this.serie, this.min, this.max, this.media, this.amostra);

  final List<num> serie;
  final int min, max;
  final double? media;
  final int? amostra;

  @override
  void paint(Canvas canvas, Size size) {
    double y(num valor) => size.height * (valor - min) / (max - min);
    double x(int index) => serie.length == 1
        ? size.width / 2
        : size.width * index / (serie.length - 1);

    final grade = Paint()..color = Colors.white12;
    for (final altura in [0.0, size.height / 2, size.height]) {
      canvas.drawLine(Offset(0, altura), Offset(size.width, altura), grade);
    }
    final linha = Path();
    for (var i = 0; i < serie.length; i++) {
      if (i == 0) {
        linha.moveTo(x(i), y(serie[i]));
      } else {
        linha.lineTo(x(i), y(serie[i]));
      }
    }
    final verde = Paint()..color = StriderUI.activeText;
    if (serie.length == 1) {
      canvas.drawCircle(Offset(x(0), y(serie.first)), 3.5, verde);
    } else {
      canvas.drawPath(
        Path.from(linha)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close(),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              StriderUI.activeText.withValues(alpha: .24),
              Colors.transparent,
            ],
          ).createShader(Offset.zero & size),
      );
      canvas.drawPath(
        linha,
        Paint()
          ..color = StriderUI.activeText
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round,
      );
    }
    if (media case final valor?) {
      final tracejado = Paint()..color = Colors.white54;
      for (double i = 0; i < size.width; i += 10) {
        canvas.drawLine(
          Offset(i, y(valor)),
          Offset(math.min(i + 5, size.width), y(valor)),
          tracejado,
        );
      }
    }
    if (amostra case final index?) {
      final ponto = Offset(x(index), y(serie[index]));
      canvas.drawLine(
        Offset(ponto.dx, 0),
        Offset(ponto.dx, size.height),
        grade,
      );
      canvas.drawCircle(ponto, 6, Paint()..color = StriderUI.surface);
      canvas.drawCircle(ponto, 4, verde);
    }
  }

  @override
  bool shouldRepaint(_AreaRitmo old) =>
      old.serie != serie ||
      old.min != min ||
      old.max != max ||
      old.media != media ||
      old.amostra != amostra;
}

List<LatLng> _trechoRp(List<LatLng> rota, EsforcoRp marca) {
  if (rota.length < 2 ||
      marca.fim > rota.length - 1 ||
      marca.inicio < 0 ||
      marca.fim <= marca.inicio) {
    return [];
  }
  LatLng interpolar(double indice) {
    final a = rota[indice.floor()], b = rota[indice.ceil()];
    final fracao = indice - indice.floor();
    var deltaLng = b.longitude - a.longitude;
    if (deltaLng.abs() > 180) deltaLng -= deltaLng.sign * 360;
    return LatLng(
      a.latitude + (b.latitude - a.latitude) * fracao,
      (a.longitude + deltaLng * fracao + 540) % 360 - 180,
    );
  }

  return [
    interpolar(marca.inicio),
    for (var i = marca.inicio.floor() + 1; i < marca.fim; i++) rota[i],
    interpolar(marca.fim),
  ];
}
