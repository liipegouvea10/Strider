import 'package:strider/l10n/texto_strider.dart';
import '../ui/conquistas_periodo.dart';
import '../compartilhamento/tela_compartilhar_atividade.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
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
    final mapaComReproducao =
        rota.length >= 2 && ConfiguracaoMapbox.configurado;
    final maior = linhas.fold<double>(
      0,
      (m, l) => math.max(m, l['m'] / l['s']),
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
      'Minha corrida',
    ].whereType<String>().firstWhere((texto) => texto.trim().isNotEmpty);
    final metrics = <(IconData, String, String)>[
      (Icons.directions_run, 'Distância', '${km.toStringAsFixed(2)} km'),
      (
        Icons.timer_outlined,
        'Tempo',
        seg >= 3600
            ? '${seg ~/ 3600}h ${(seg.toInt() % 3600) ~/ 60}min ${seg.toInt() % 60}s'
            : tempoFeed(seg.toInt()),
      ),
      (
        Icons.speed_outlined,
        'Ritmo médio',
        km > 0 ? '${ritmo(seg / km)} /km' : '—',
      ),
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
                          const _LinhaParcial(
                            km: 'Km',
                            ritmo: 'Ritmo',
                            elevacao: 'Elev.',
                            header: true,
                          ),
                          const SizedBox(height: 6),
                          for (final (i, l) in linhas.indexed)
                            _LinhaParcial(
                              km: l['m'] >= 999.99
                                  ? '${i + 1}'
                                  : (l['m'] / 1000)
                                        .toStringAsFixed(l['m'] < 100 ? 2 : 1)
                                        .replaceAll('.', ','),
                              ritmo: ritmo(l['s'] * 1000 / l['m']),
                              elevacao:
                                  l['e'] is num && (l['e'] as num).isFinite
                                  ? '${l['e'].round()} m'
                                  : '—',
                              progresso: (l['m'] / l['s'] / maior)
                                  .clamp(0.0, 1.0)
                                  .toDouble(),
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
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextoStrider(
                  'Ritmo',
                  key: const ValueKey('grafico-ritmo-titulo'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (serie.isNotEmpty)
                  Text(
                    '${ritmo(serie.reduce(math.min))} – ${ritmo(serie.reduce(math.max))} /km',
                    style: StriderUI.metricaCorrida.copyWith(
                      fontSize: 16,
                      color: Colors.white60,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (serie.isEmpty)
              const TextoStrider('Sem amostras de ritmo.')
            else
              RepaintBoundary(
                child: SizedBox(
                  height: 140,
                  width: double.infinity,
                  child: CustomPaint(painter: _AreaRitmo(serie)),
                ),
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
              Icon(item.$1, size: 14, color: StriderUI.primary),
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
    required this.ritmo,
    required this.elevacao,
    this.header = false,
    this.progresso = 0,
  });
  final String km, ritmo, elevacao;
  final bool header;
  final double progresso;
  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context);
    final style = header
        ? Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: Colors.white54)
        : StriderUI.metricaCorrida.copyWith(fontSize: 16);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SizedBox(
            width: scale.scale(32),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(km, style: style),
            ),
          ),
          SizedBox(
            width: scale.scale(49),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(ritmo, style: style),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: header
                  ? const SizedBox()
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: progresso,
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF12834C), StriderUI.activeText],
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x2220D978),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ),
          SizedBox(
            width: scale.scale(52),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(elevacao, style: style),
            ),
          ),
        ],
      ),
    );
  }
}

class _AreaRitmo extends CustomPainter {
  const _AreaRitmo(this.serie);
  final List<num> serie;
  @override
  void paint(Canvas c, Size s) {
    final min = serie.reduce(math.min), max = serie.reduce(math.max);
    final path = Path();
    for (var i = 0; i < serie.length; i++) {
      final x = i * s.width / math.max(1, serie.length - 1),
          y =
              8 +
              (s.height - 16) *
                  (min == max ? .5 : (serie[i] - min) / (max - min));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    if (serie.length == 1) path.relativeLineTo(s.width, 0);
    c.drawPath(
      Path.from(path)
        ..lineTo(s.width, s.height)
        ..lineTo(0, s.height)
        ..close(),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            StriderUI.activeText.withValues(alpha: .45),
            StriderUI.activeText.withValues(alpha: .04),
          ],
        ).createShader(Offset.zero & s),
    );
    c.drawPath(
      path,
      Paint()
        ..color = StriderUI.activeText
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_AreaRitmo old) => old.serie != serie;
}
