import 'package:strider/l10n/texto_strider.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;

import '../compartilhamento/cartao_atividade.dart' show TracadoAdesivo;
import '../ui/feedback_strider.dart' show reduzirAnimacoes;
import 'configuracao_mapbox.dart';
import 'marcadores_percurso.dart';
import 'trechos_percurso.dart';
import 'percurso_reproduzivel.dart';

const _fonteReproducao = 'strider-route-replay';
const _camadaRota = 'strider-route-line';
const _contornoRota = 'strider-route-outline';
const _preferenciaMapa = 'strider_live_map_style';
const _realceReproducao = corPercurso;
const _quadroVazio = '{"type":"FeatureCollection","features":[]}';

enum _EstiloMapa {
  original('Mapa original', Icons.map_outlined, mb.MapboxStyles.STANDARD),
  ruas('Ruas', Icons.signpost_outlined, 'mapbox://styles/mapbox/streets-v12'),
  hibrido(
    'Satélite híbrido',
    Icons.satellite_alt_outlined,
    mb.MapboxStyles.STANDARD_SATELLITE,
  );

  const _EstiloMapa(this.rotulo, this.icone, this.uri);
  final String rotulo;
  final IconData icone;
  final String uri;
}

/// Map rendering only: Geolocator remains the source of recording and metrics.
class MapaCorridaMapbox extends StatefulWidget {
  const MapaCorridaMapbox({
    super.key,
    required this.posicao,
    required this.rota,
    this.preview = false,
    this.inclinacaoPrevia = 0,
    this.fallbackPrevia,
    this.recarregarPrevia = true,
    this.trechoVisivel = false,
    this.ornamentsAtBottom = false,
    this.gpsInterrompido = false,
    this.tituloReproducao,
    this.preencherAltura = false,
    this.posicaoConfirmada = true,
  });
  final bool preview, preencherAltura, posicaoConfirmada;
  final double inclinacaoPrevia;
  final Widget? fallbackPrevia;
  final bool recarregarPrevia, trechoVisivel;
  final String? tituloReproducao;
  final bool ornamentsAtBottom;
  final bool gpsInterrompido;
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
          ponto[chaveInicioTrecho] == 1
              ? InicioTrecho(lat.toDouble(), lng.toDouble())
              : LatLng(lat.toDouble(), lng.toDouble()),
];

Map<String, dynamic> geometriaRotaMapbox(List<LatLng> points) => {
  'type': 'FeatureCollection',
  'features': [
    for (final trecho in trechosPercurso(points))
      if (trecho.length >= 2)
        {
          'type': 'Feature',
          'properties': <String, dynamic>{},
          'geometry': {
            'type': 'LineString',
            'coordinates': trecho
                .map((p) => [p.longitude, p.latitude])
                .toList(),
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
  final _gestos = <StreamSubscription<mb.MapContentGestureContext>>[];
  late mb.CameraViewportState _viewport;
  _EstiloMapa _estilo = _EstiloMapa.original;
  late bool _inclinada;
  bool _hibridoAlternativo = false;
  String get _uriEstilo => _hibridoAlternativo
      ? 'mapbox://styles/mapbox/satellite-streets-v12'
      : _estilo.uri;
  bool _seguirPosicao = true;
  bool _preservarCamera = false;
  bool _mudandoVista = false;
  bool get _aoVivo => widget.ornamentsAtBottom && !widget.preview;
  bool get _exibirControles => _aoVivo || widget.tituloReproducao != null;
  double get _pitch => _inclinada ? 45 : 0;
  bool get _contornarRota => _estilo == _EstiloMapa.hibrido;
  bool get _temPosicao => widget.posicaoConfirmada || widget.rota.isNotEmpty;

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
    _inclinada = !widget.preview || widget.inclinacaoPrevia > 0;
    _viewport = _cameraInicial();
    if (ConfiguracaoMapbox.configurado) {
      _aguardarMapa();
      if (_aoVivo) unawaited(_restaurarVista());
    }
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _tempoDeCarregamento?.cancel();
    _cancelarGestos();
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

  mb.CameraViewportState _cameraInicial() =>
      mb.CameraViewportState(center: _center, zoom: 16.5, pitch: _pitch);

  Future<void> _restaurarVista() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final vista = prefs.getStringList(_preferenciaMapa);
      if (!mounted || _generation != 0 || _mudandoVista || vista?.length != 2) {
        return;
      }
      final estilo = _EstiloMapa.values.asNameMap()[vista!.first];
      if (estilo != null) {
        await _mudarVista(estilo, vista.last == '3D', salvar: false);
      }
    } catch (_) {
      debugPrint('Strider: preferência de mapa indisponível.');
    }
  }

  Future<void> _mudarVista(
    _EstiloMapa estilo,
    bool inclinada, {
    bool salvar = true,
  }) async {
    if (_mudandoVista || (estilo == _estilo && inclinada == _inclinada)) return;
    _mudandoVista = true;
    final generation = _generation;
    try {
      mb.CameraState? camera;
      if (_map case final map?) {
        try {
          camera = await map.getCameraState();
        } catch (_) {
          // Sem câmera nativa, use a posição atual ou enquadre a rota novamente.
        }
      }
      if (!mounted || generation != _generation) return;
      if (_estilo != estilo) _hibridoAlternativo = false;
      _estilo = estilo;
      _inclinada = inclinada;
      _repetir(camera);
      if (_aoVivo && salvar) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList(_preferenciaMapa, [
          estilo.name,
          inclinada ? '3D' : '2D',
        ]);
      }
    } catch (_) {
      debugPrint('Strider: não foi possível salvar a preferência de mapa.');
    } finally {
      _mudandoVista = false;
    }
  }

  void _cancelarGestos() {
    for (final gesto in _gestos) {
      unawaited(gesto.cancel());
    }
    _gestos.clear();
  }

  void _observarGestos(mb.MapboxMap map) {
    _cancelarGestos();
    for (final gesto in [
      map.gestures.pan,
      map.gestures.zoom,
      map.gestures.rotate,
      map.gestures.pitch,
    ]) {
      _gestos.add(
        gesto.gestureEvents.listen((evento) {
          if (mounted &&
              identical(_map, map) &&
              evento.gestureState == mb.GestureState.started) {
            _soltarCamera();
          }
        }),
      );
    }
  }

  void _soltarCamera() {
    if (!_seguirPosicao || !_ready) return;
    setState(() => _seguirPosicao = false);
  }

  void _recentralizar() {
    if (!_ready || !_temPosicao) return;
    setState(() {
      _seguirPosicao = true;
      _preservarCamera = false;
    });
    _atualizar();
  }

  Future<void> _selecionarEstilo() async {
    final selecionado = await showModalBottomSheet<_EstiloMapa>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: TextoStrider('Tipo de mapa')),
            for (final estilo in _EstiloMapa.values)
              ListTile(
                leading: Icon(estilo.icone),
                title: TextoStrider(estilo.rotulo),
                selected: estilo == _estilo,
                selectedColor: corPercurso,
                trailing: estilo == _estilo
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(context, estilo),
              ),
          ],
        ),
      ),
    );
    if (!mounted || selecionado == null || selecionado == _estilo) return;
    await _mudarVista(selecionado, selecionado == _EstiloMapa.original);
  }

  void _aguardarMapa() {
    _tempoDeCarregamento?.cancel();
    _tempoDeCarregamento = Timer(const Duration(seconds: 15), () {
      if (!mounted) return;
      if (!_mapaCarregado && _tentarHibridoAlternativo(_generation)) return;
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
        oldWidget.posicaoConfirmada != widget.posicaoConfirmada ||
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
      if (_estilo == _EstiloMapa.original) {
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
      }
      await map.addSource(
        mb.GeoJsonSource(
          id: 'strider-route',
          data: jsonEncode(geometriaRotaMapbox(widget.rota)),
          lineMetrics: widget.tituloReproducao == null ? null : true,
        ),
      );
      if (_contornarRota) {
        await map.addLayer(
          mb.LineLayer(
            id: _contornoRota,
            sourceId: 'strider-route',
            slot: 'top',
            lineColor: 0xFF111414,
            lineWidth: 7,
            lineCap: mb.LineCap.ROUND,
            lineJoin: mb.LineJoin.ROUND,
          ),
        );
      }
      await map.addLayer(
        mb.LineLayer(
          id: _camadaRota,
          sourceId: 'strider-route',
          slot: 'top',
          lineColor: corPercurso.toARGB32(),
          lineWidth: _contornarRota ? 4 : 2.4,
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
              await imagemMarcadorPercurso(
                tipo,
                trechoVisivel: widget.trechoVisivel,
              ),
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
      final top = widget.preview || _aoVivo
          ? 12.0
          : MediaQuery.paddingOf(context).top + 74;
      const bottom = 12.0;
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
      : _temPosicao
      ? _pontoMapbox(widget.posicao)
      : const {'type': 'FeatureCollection', 'features': []};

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
                _pitch,
              )
            : mb.CameraOptions(center: _center, pitch: _pitch);
        if (!mounted || generation != _generation) return;
        if (!_preservarCamera &&
            (widget.preview || (_seguirPosicao && _temPosicao))) {
          await map.easeTo(
            camera,
            mb.MapAnimationOptions(duration: 800, startDelay: 0),
          );
        }
        if (!mounted || generation != _generation) return;
        _preservarCamera = false;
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

  Future<void> _recortarRota(mb.MapboxMap map, double progresso) async {
    final recorte = progresso < 1 ? [progresso, 1.0] : [0.0, 0.0];
    await map.setStyleLayerProperty(_camadaRota, 'line-trim-offset', recorte);
    if (_contornarRota && mounted && identical(_map, map)) {
      await map.setStyleLayerProperty(
        _contornoRota,
        'line-trim-offset',
        recorte,
      );
    }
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
          await _recortarRota(map, progresso);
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
          await _recortarRota(map, 1);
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

  Widget _controle(
    String rotulo,
    Widget icone,
    VoidCallback? onPressed, {
    bool ativo = false,
  }) => IconButton(
    tooltip: mensagemStrider(context, rotulo),
    icon: icone,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      minimumSize: const Size.square(46),
      backgroundColor: const Color(0xED151817),
      foregroundColor: ativo ? corPercurso : Colors.white,
      disabledBackgroundColor: const Color(0xED151817),
      disabledForegroundColor: Colors.white38,
      side: const BorderSide(color: Colors.white24),
    ),
  );

  bool _tentarHibridoAlternativo(int generation) {
    if (_estilo != _EstiloMapa.hibrido ||
        _hibridoAlternativo ||
        _mudandoVista) {
      return false;
    }
    _hibridoAlternativo = true;
    unawaited(() async {
      mb.CameraState? camera;
      try {
        camera = await _map?.getCameraState();
      } catch (_) {
        // Use o enquadramento inicial quando a câmera estiver indisponível.
      }
      if (mounted && generation == _generation && !_mudandoVista) {
        _repetir(camera);
      }
    }());
    return true;
  }

  void _repetir([mb.CameraState? camera]) {
    _cancelarGestos();
    setState(() {
      _preservarCamera = camera != null;
      _viewport = camera == null
          ? _cameraInicial()
          : mb.CameraViewportState(
              center: camera.center,
              zoom: camera.zoom,
              pitch: _pitch,
              bearing: camera.bearing,
            );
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
            ], inicios: iniciosDosTrechos(widget.rota)),
          ),
        );
      }
      return _EstadoMapa(
        texto: widget.gpsInterrompido
            ? 'Mapa ainda não disponível.'
            : 'Mapa ainda não disponível.\nO GPS continua disponível para registrar seu treino.',
        rota: widget.ornamentsAtBottom ? widget.rota : const [],
      );
    }
    final generation = _generation;
    final mapa = Stack(
      fit: StackFit.expand,
      children: [
        mb.MapWidget(
          key: ValueKey('strider-mapbox-$generation'),
          styleUri: _uriEstilo,
          viewport: _viewport,
          onMapCreated: (map) {
            if (!mounted || generation != _generation) return;
            _map = map;
            if (_aoVivo) _observarGestos(map);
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
              if (_tentarHibridoAlternativo(generation)) return;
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
        if (_estilo == _EstiloMapa.hibrido &&
            (!_mapaCarregado || _erro != null))
          ColoredBox(
            color: const Color(0xFF101412),
            child: Center(
              child: _erro != null || (_falhaNosBlocos && _hibridoAlternativo)
                  ? TextButton.icon(
                      onPressed: () =>
                          _mudarVista(_EstiloMapa.ruas, false, salvar: false),
                      icon: const Icon(Icons.map_outlined),
                      label: const TextoStrider('Usar mapa de ruas'),
                    )
                  : const CircularProgressIndicator(),
            ),
          )
        else if (_erro != null && widget.fallbackPrevia != null)
          Stack(
            fit: StackFit.expand,
            children: [
              widget.fallbackPrevia!,
              if (widget.recarregarPrevia)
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
        if (_exibirControles && (_ready || _erro != null))
          Positioned(
            right: 16,
            top: _aoVivo || _erro != null ? null : 12,
            bottom: _aoVivo
                ? 54
                : _erro != null
                ? 12
                : null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _controle(
                  'Tipo de mapa',
                  const Icon(Icons.layers_outlined, size: 21),
                  _reproduzindo ? null : _selecionarEstilo,
                ),
                const SizedBox(height: 8),
                _controle(
                  _inclinada ? 'Ver em 2D' : 'Ver em 3D',
                  Text(
                    _inclinada ? '3D' : '2D',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  _reproduzindo || !_ready
                      ? null
                      : () => _mudarVista(_estilo, !_inclinada),
                  ativo: _inclinada,
                ),
                if (_aoVivo) ...[
                  const SizedBox(height: 8),
                  _controle(
                    'Centralizar minha posição',
                    Icon(
                      _seguirPosicao
                          ? Icons.my_location
                          : Icons.location_searching,
                      size: 20,
                    ),
                    _ready && _temPosicao ? _recentralizar : null,
                    ativo: _seguirPosicao && _temPosicao,
                  ),
                ],
              ],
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
      child: SingleChildScrollView(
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
                    ], inicios: iniciosDosTrechos(rota)),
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
