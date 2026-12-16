import 'package:strider/l10n/texto_strider.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;

import '../compartilhamento/cartao_atividade.dart' show TracadoAdesivo;
import '../ui/feedback_strider.dart' show reduzirAnimacoes;
import 'configuracao_mapbox.dart';
import 'marcadores_percurso.dart';
import 'percurso_reproduzivel.dart';

const _fonteReproducao = 'strider-route-replay';
const _camadaRota = 'strider-route-line';
const _realceReproducao = corPercurso;
const _quadroVazio = '{"type":"FeatureCollection","features":[]}';

/// Map rendering only: Geolocator remains the source of recording and metrics.
class MapaCorridaMapbox extends StatefulWidget {
  const MapaCorridaMapbox({
    super.key,
    required this.posicao,
    required this.rota,
    this.preview = false,
    this.inclinacaoPrevia = 0,
    this.fallbackPrevia,
    this.ornamentsAtBottom = false,
    this.tituloReproducao,
    this.preencherAltura = false,
  });
  final bool preview, preencherAltura;
  final double inclinacaoPrevia;
  final Widget? fallbackPrevia;
  final String? tituloReproducao;
  final bool ornamentsAtBottom;
  final LatLng posicao;
  final List<LatLng> rota;
  @override
  State<MapaCorridaMapbox> createState() => _MapaCorridaMapboxState();
}

List<LatLng> coordenadasRotaMapbox(Object? rota) => [
  for (final ponto in (rota is List ? rota : const []).whereType<Map>())
    if (ponto['lat'] case final num lat)
      if (ponto['lng'] case final num lng)
        if (lat.abs() <= 90 && lng.abs() <= 180)
          LatLng(lat.toDouble(), lng.toDouble()),
];

Map<String, dynamic> geometriaRotaMapbox(List<LatLng> points) => {
  'type': 'FeatureCollection',
  'features': [
    if (points.length >= 2)
      {
        'type': 'Feature',
        'properties': <String, dynamic>{},
        'geometry': {
          'type': 'LineString',
          'coordinates': points.map((p) => [p.longitude, p.latitude]).toList(),
        },
      },
  ],
};

Map<String, dynamic> extremosRotaMapbox(List<LatLng> pontos) => {
  'type': 'FeatureCollection',
  'features': [
    if (pontos.length >= 2)
      if (pontos.first == pontos.last)
        _pontoMapbox(pontos.first, marcador: MarcadorPercurso.largadaEChegada)
      else ...[
        _pontoMapbox(pontos.first, marcador: MarcadorPercurso.largada),
        _pontoMapbox(pontos.last, marcador: MarcadorPercurso.chegada),
      ],
  ],
};

Map<String, dynamic> _pontoMapbox(
  LatLng ponto, {
  MarcadorPercurso? marcador,
  Map<String, dynamic> propriedades = const {},
}) => {
  'type': 'Feature',
  'properties': {
    ...propriedades,
    if (marcador != null) 'marcador': marcador.name,
  },
  'geometry': {
    'type': 'Point',
    'coordinates': [ponto.longitude, ponto.latitude],
  },
};

class _MapaCorridaMapboxState extends State<MapaCorridaMapbox>
    with WidgetsBindingObserver {
  mb.MapboxMap? _map;
  bool _ready = false, _updating = false, _dirty = false;
  bool _configurandoEstilo = false;
  bool _mapaCarregado = false, _falhaNosBlocos = false;
  bool _reproducaoConfigurada = false;
  bool _reproduzindo = false,
      _reproduzido = false,
      _interromperReproducao = false;
  PercursoReproduzivel? _percursoReproduzivel;
  mb.CameraOptions? _cameraPercurso;
  Timer? _tempoDeCarregamento;
  String? _erro;
  int _generation = 0;
  mb.Point get _center => mb.Point(
    coordinates: mb.Position(widget.posicao.longitude, widget.posicao.latitude),
  );

  @override
  void initState() {
    super.initState();
    if (ConfiguracaoMapbox.configurado) _aguardarMapa();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _tempoDeCarregamento?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.ornamentsAtBottom &&
        (_erro != null || _falhaNosBlocos)) {
      _repetir();
    }
    if (state != AppLifecycleState.resumed && _reproduzindo) {
      _interromperReproducao = true;
    }
  }

  void _aguardarMapa() {
    _tempoDeCarregamento?.cancel();
    _tempoDeCarregamento = Timer(const Duration(seconds: 15), () {
      if (!mounted) return;
      if (!_ready && _erro == null) {
        setState(
          () => _erro = 'O mapa demorou para carregar. Tente novamente.',
        );
      } else if (_ready && !_mapaCarregado && !_falhaNosBlocos) {
        setState(() => _falhaNosBlocos = true);
      }
    });
  }

  @override
  void didUpdateWidget(covariant MapaCorridaMapbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.posicao != widget.posicao ||
        oldWidget.rota.length != widget.rota.length ||
        (widget.rota.isNotEmpty &&
            (oldWidget.rota.first != widget.rota.first ||
                oldWidget.rota.last != widget.rota.last))) {
      if (_reproduzindo) _interromperReproducao = true;
      _atualizar();
    }
  }

  Future<void> _estiloPronto(int generation) async {
    final map = _map;
    if (map == null ||
        !mounted ||
        generation != _generation ||
        _configurandoEstilo ||
        _ready) {
      return;
    }
    _configurandoEstilo = true;
    try {
      try {
        await map.setStyleImportConfigProperty(
          'basemap',
          'lightPreset',
          'night',
        );
        await map.setStyleImportConfigProperty(
          'basemap',
          'theme',
          'monochrome',
        );
      } catch (_) {
        debugPrint('Strider: tema do mapa indisponível.');
      }
      await map.addSource(
        mb.GeoJsonSource(
          id: 'strider-route',
          data: jsonEncode(geometriaRotaMapbox(widget.rota)),
          lineMetrics: widget.tituloReproducao == null ? null : true,
        ),
      );
      await map.addLayer(
        mb.LineLayer(
          id: _camadaRota,
          sourceId: 'strider-route',
          slot: 'top',
          lineColor: corPercurso.toARGB32(),
          lineWidth: 2.4,
          lineCap: mb.LineCap.ROUND,
          lineJoin: mb.LineJoin.ROUND,
          lineEmissiveStrength: .65,
        ),
      );
      await map.addSource(
        mb.GeoJsonSource(
          id: 'strider-position',
          data: jsonEncode(_dadosMarcadores()),
        ),
      );
      if (widget.preview) {
        if (widget.tituloReproducao != null) {
          try {
            await _configurarReproducao(map);
            if (!mounted || generation != _generation) return;
            _reproducaoConfigurada = true;
          } catch (_) {
            debugPrint('Strider: reprodução de percurso indisponível.');
          }
        }
        try {
          for (final tipo in MarcadorPercurso.values) {
            await map.addImage(
              tipo.name,
              2,
              await imagemMarcadorPercurso(tipo),
            );
          }
          await map.addLayer(
            mb.SymbolLayer(
              id: 'strider-route-endpoints',
              sourceId: 'strider-position',
              slot: 'top',
              iconImageExpression: ['get', 'marcador'],
              iconAllowOverlap: true,
              iconIgnorePlacement: true,
            ),
          );
        } catch (_) {
          debugPrint('Strider: marcadores do percurso indisponíveis.');
        }
      } else {
        await map.addLayer(
          mb.CircleLayer(
            id: 'strider-position-dot',
            sourceId: 'strider-position',
            slot: 'top',
            circleRadius: 8,
            circleColor: corPercurso.toARGB32(),
            circleStrokeColor: 0xFF141414,
            circleStrokeWidth: 2,
            circleEmissiveStrength: 1,
          ),
        );
      }
      if (!mounted || generation != _generation) return;
      setState(() {
        _ready = true;
        _erro = null;
      });
      _atualizar();
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() => _erro = 'Não foi possível carregar o traçado no mapa.');
      }
      return;
    } finally {
      if (generation == _generation) _configurandoEstilo = false;
    }
    try {
      // A régua fica no topo e os créditos do mapa ficam nos cantos inferiores.
      final top = widget.preview
          ? 12.0
          : MediaQuery.paddingOf(context).top + 210;
      final bottom = widget.ornamentsAtBottom
          ? MediaQuery.paddingOf(context).bottom + 110
          : 12.0;
      await map.scaleBar.updateSettings(
        mb.ScaleBarSettings(
          position: mb.OrnamentPosition.TOP_LEFT,
          marginTop: top,
          marginLeft: 16,
        ),
      );
      await map.logo.updateSettings(
        mb.LogoSettings(
          enabled: true,
          position: mb.OrnamentPosition.BOTTOM_LEFT,
          marginLeft: 16,
          marginTop: 0,
          marginBottom: bottom,
        ),
      );
      await map.attribution.updateSettings(
        mb.AttributionSettings(
          enabled: true,
          clickable: true,
          position: mb.OrnamentPosition.BOTTOM_RIGHT,
          marginRight: 16,
          marginTop: 0,
          marginBottom: bottom,
        ),
      );
    } catch (_) {
      debugPrint(
        'Strider: não foi possível reposicionar os controles do mapa.',
      );
    }
  }

  Map<String, dynamic> _dadosMarcadores() => widget.preview
      ? extremosRotaMapbox(widget.rota)
      : _pontoMapbox(widget.posicao);

  void _atualizar() {
    _dirty = true;
    if (_ready && !_updating) unawaited(_enviarAtualizacoes());
  }

  Future<void> _enviarAtualizacoes() async {
    _updating = true;
    final map = _map;
    final generation = _generation;
    try {
      while (_dirty &&
          mounted &&
          _ready &&
          generation == _generation &&
          map != null) {
        _dirty = false;
        await map.setStyleSourceProperty(
          'strider-route',
          'data',
          jsonEncode(geometriaRotaMapbox(widget.rota)),
        );
        await map.setStyleSourceProperty(
          'strider-position',
          'data',
          jsonEncode(_dadosMarcadores()),
        );
        final camera = widget.preview && widget.rota.length >= 2
            ? await map.cameraForCoordinates(
                widget.rota
                    .map(
                      (p) => mb.Point(
                        coordinates: mb.Position(p.longitude, p.latitude),
                      ),
                    )
                    .toList(),
                // Reserva espaço para a régua, os créditos e os rótulos das bandeiras.
                mb.MbxEdgeInsets(top: 40, left: 36, bottom: 62, right: 36),
                0,
                widget.inclinacaoPrevia,
              )
            : mb.CameraOptions(
                center: _center,
                zoom: 16.5,
                pitch: widget.preview ? widget.inclinacaoPrevia : 45,
              );
        await map.easeTo(
          camera,
          mb.MapAnimationOptions(duration: 800, startDelay: 0),
        );
        if (mounted && generation == _generation && _reproducaoConfigurada) {
          setState(() {
            _cameraPercurso = camera;
            _percursoReproduzivel = PercursoReproduzivel(widget.rota);
          });
        }
      }
    } catch (_) {
      // Retente com a próxima posição sem encobrir o mapa já desenhado.
      debugPrint('Strider: não foi possível atualizar o traçado do mapa.');
    } finally {
      _updating = false;
      if (mounted && generation != _generation && _ready && _dirty) {
        unawaited(_enviarAtualizacoes());
      }
    }
  }

  Future<void> _configurarReproducao(mb.MapboxMap map) async {
    await map.addSource(
      mb.GeoJsonSource(id: _fonteReproducao, data: _quadroVazio),
    );
    await map.addLayer(
      mb.CircleLayer(
        id: 'strider-replay-pulse',
        sourceId: _fonteReproducao,
        slot: 'top',
        filter: const [
          '==',
          ['get', 'tipo'],
          'pulso',
        ],
        circleColor: Colors.transparent.toARGB32(),
        circleRadiusExpression: const ['get', 'raio'],
        circleStrokeWidth: 1.6,
        circleStrokeColor: _realceReproducao.toARGB32(),
        circleStrokeOpacityExpression: const ['get', 'opacidade'],
        circleEmissiveStrength: 1,
      ),
    );
    await map.addLayer(
      mb.CircleLayer(
        id: 'strider-replay-dot',
        sourceId: _fonteReproducao,
        slot: 'top',
        filter: const [
          '==',
          ['get', 'tipo'],
          'ponto',
        ],
        circleRadius: 3.6,
        circleColor: _realceReproducao.toARGB32(),
        circleStrokeWidth: 1.1,
        circleStrokeColor: 0xFF141414,
        circleEmissiveStrength: 1,
      ),
    );
  }

  Future<void> _reproduzir() async {
    final map = _map;
    final camera = _cameraPercurso;
    final percurso = _percursoReproduzivel;
    if (map == null ||
        camera == null ||
        percurso == null ||
        !percurso.disponivel ||
        _reproduzindo ||
        reduzirAnimacoes(context)) {
      return;
    }
    final generation = _generation;
    bool valido() => mounted && generation == _generation;
    setState(() {
      _reproduzindo = true;
      _interromperReproducao = false;
    });
    var concluido = false;
    try {
      await map.cancelCameraAnimation();
      if (!valido()) return;
      await map.setCamera(camera);
      const duracao = PercursoReproduzivel.duracaoMs;
      const pulso = PercursoReproduzivel.pulsoMs;
      final relogio = Stopwatch()..start();
      double? anterior;
      while (valido() && !_interromperReproducao) {
        final tempo = relogio.elapsedMilliseconds;
        if (tempo >= duracao + pulso) {
          concluido = true;
          break;
        }
        final progresso = (tempo / duracao).clamp(0.0, 1.0);
        if (progresso != anterior) {
          await map.setStyleLayerProperty(
            _camadaRota,
            'line-trim-offset',
            progresso < 1 ? [progresso, 1.0] : [0.0, 0.0],
          );
          anterior = progresso;
        }
        if (!valido() || _interromperReproducao) break;
        final fasePulso = tempo < pulso
            ? tempo / pulso
            : tempo >= duracao
            ? (tempo - duracao) / pulso
            : null;
        await map.setStyleSourceProperty(
          _fonteReproducao,
          'data',
          jsonEncode({
            'type': 'FeatureCollection',
            'features': [
              if (fasePulso != null)
                _pontoMapbox(
                  tempo < pulso ? percurso.largada : percurso.chegada,
                  propriedades: {
                    'tipo': 'pulso',
                    'raio': 9 + 16 * Curves.easeOut.transform(fasePulso),
                    'opacidade': .78 * (1 - fasePulso),
                  },
                ),
              if (tempo > 32 && progresso < 1)
                _pontoMapbox(
                  percurso.posicaoEm(progresso),
                  propriedades: const {'tipo': 'ponto'},
                ),
            ],
          }),
        );
        final espera = 32 - (relogio.elapsedMilliseconds - tempo);
        if (espera > 0) {
          await Future<void>.delayed(Duration(milliseconds: espera));
        }
      }
    } catch (_) {
      debugPrint('Strider: a reprodução do percurso foi interrompida.');
    } finally {
      if (valido()) {
        try {
          await map.setStyleLayerProperty(_camadaRota, 'line-trim-offset', [
            0.0,
            0.0,
          ]);
          if (valido()) {
            await map.setStyleSourceProperty(
              _fonteReproducao,
              'data',
              _quadroVazio,
            );
          }
        } catch (_) {
          if (valido()) _repetir();
        }
        if (valido()) {
          setState(() {
            _reproduzindo = false;
            _reproduzido = concluido;
          });
        }
      }
    }
  }

  Widget _cabecalhoReproducao(String titulo) {
    final mostrarBotao =
        _percursoReproduzivel?.disponivel == true && !reduzirAnimacoes(context);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: mostrarBotao ? 5 : 16,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 4,
        children: [
          Text(
            titulo,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Colors.white54,
              letterSpacing: .8,
            ),
          ),
          if (mostrarBotao)
            TextButton.icon(
              onPressed: _reproduzindo || _erro != null || _falhaNosBlocos
                  ? null
                  : _reproduzir,
              icon: Icon(
                _reproduzindo
                    ? Icons.route_outlined
                    : _reproduzido
                    ? Icons.replay_rounded
                    : Icons.play_arrow_rounded,
                size: 17,
                color: _realceReproducao,
              ),
              label: Text(
                _reproduzindo
                    ? 'Reproduzindo'
                    : _reproduzido
                    ? 'Rever percurso'
                    : 'Reproduzir percurso',
              ),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFE1E1E1),
                disabledForegroundColor: const Color(0xFFB9B9B9),
                backgroundColor: const Color(0xFF181818),
                disabledBackgroundColor: const Color(0xFF181818),
                side: const BorderSide(color: Color(0xFF464646)),
                textStyle: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                minimumSize: const Size(0, 32),
              ),
            ),
        ],
      ),
    );
  }

  void _repetir() {
    setState(() {
      _generation++;
      _ready = false;
      _configurandoEstilo = false;
      _mapaCarregado = false;
      _falhaNosBlocos = false;
      _reproducaoConfigurada = false;
      _reproduzindo = false;
      _reproduzido = false;
      _cameraPercurso = null;
      _percursoReproduzivel = null;
      _erro = null;
      _map = null;
    });
    _aguardarMapa();
  }

  @override
  Widget build(BuildContext context) {
    if (!ConfiguracaoMapbox.configurado) {
      if (widget.preencherAltura && widget.rota.length >= 2) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: CustomPaint(
            painter: TracadoAdesivo([
              for (final ponto in widget.rota)
                Offset(ponto.longitude, -ponto.latitude),
            ]),
          ),
        );
      }
      return _EstadoMapa(
        texto:
            'Mapa ainda não disponível.\nO GPS continua disponível para registrar seu treino.',
        rota: widget.ornamentsAtBottom ? widget.rota : const [],
      );
    }
    final generation = _generation;
    final mapa = Stack(
      fit: StackFit.expand,
      children: [
        mb.MapWidget(
          key: ValueKey('strider-mapbox-$generation'),
          styleUri: mb.MapboxStyles.STANDARD,
          viewport: mb.CameraViewportState(
            center: _center,
            zoom: 16.5,
            pitch: 45,
          ),
          onMapCreated: (map) {
            if (mounted && generation == _generation) _map = map;
          },
          onStyleLoadedListener: (_) => unawaited(_estiloPronto(generation)),
          onMapLoadedListener: (_) {
            if (!mounted || generation != _generation || _mapaCarregado) return;
            setState(() {
              _mapaCarregado = true;
              _falhaNosBlocos = false;
            });
          },
          onMapLoadErrorListener: (evento) {
            if (!mounted || generation != _generation) return;
            if (evento.type == mb.MapLoadErrorType.STYLE &&
                !_ready &&
                !_configurandoEstilo) {
              setState(
                () => _erro =
                    'Não foi possível carregar o mapa. Confira a conexão.',
              );
            } else if (!_mapaCarregado &&
                !_falhaNosBlocos &&
                (evento.type == mb.MapLoadErrorType.TILE ||
                    evento.type == mb.MapLoadErrorType.SOURCE)) {
              setState(() => _falhaNosBlocos = true);
            }
          },
        ),
        if (_erro != null && widget.fallbackPrevia != null)
          Stack(
            fit: StackFit.expand,
            children: [
              widget.fallbackPrevia!,
              Positioned(
                right: 8,
                top: 8,
                child: IconButton.filledTonal(
                  onPressed: _repetir,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Tentar carregar o mapa novamente',
                ),
              ),
            ],
          )
        else if (widget.preencherAltura && (!_ready || _erro != null))
          Center(
            child: _erro == null
                ? const CircularProgressIndicator()
                : TextButton.icon(
                    onPressed: _repetir,
                    icon: const Icon(Icons.refresh),
                    label: const TextoStrider('Recarregar mapa'),
                  ),
          )
        else if (!_ready || _erro != null)
          _EstadoMapa(
            texto: _erro != null && widget.ornamentsAtBottom
                ? 'Mapa base indisponível. O traçado aparece aqui quando o GPS registrar o percurso.'
                : _erro ?? 'Carregando mapa Mapbox…',
            rota: widget.ornamentsAtBottom ? widget.rota : const [],
            onRetry: _erro == null ? null : _repetir,
          )
        else if (_falhaNosBlocos)
          Center(
            child: FilledButton.tonalIcon(
              onPressed: _repetir,
              icon: const Icon(Icons.refresh),
              label: const TextoStrider('Recarregar mapa'),
            ),
          ),
      ],
    );
    final titulo = widget.tituloReproducao;
    if (titulo == null) return mapa;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _cabecalhoReproducao(titulo),
        if (widget.preencherAltura)
          Expanded(child: mapa)
        else
          SizedBox(height: 200, child: mapa),
      ],
    );
  }
}

class _EstadoMapa extends StatelessWidget {
  const _EstadoMapa({required this.texto, this.onRetry, this.rota = const []});
  final List<LatLng> rota;
  final String texto;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF1D1D1D), Color(0xFF131313)],
      ),
    ),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SizedBox(
          width: 280,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.map_outlined,
                color: Color(0xFFFFFFFF),
                size: 38,
              ),
              const SizedBox(height: 12),
              Text(
                texto,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              if (rota.length > 1)
                SizedBox(
                  height: 124,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: TracadoAdesivo([
                      for (final ponto in rota)
                        Offset(ponto.longitude, -ponto.latitude),
                    ]),
                  ),
                ),
              if (onRetry != null)
                TextButton(
                  onPressed: onRetry,
                  child: const TextoStrider('Tentar novamente'),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
