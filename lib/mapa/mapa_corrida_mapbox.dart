import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;
import 'configuracao_mapbox.dart';

/// Map rendering only: Geolocator remains the source of recording and metrics.
class MapaCorridaMapbox extends StatefulWidget {
  const MapaCorridaMapbox({
    super.key,
    required this.posicao,
    required this.rota,
    this.preview = false,
  });
  final bool preview;
  final LatLng posicao;
  final List<LatLng> rota;
  @override
  State<MapaCorridaMapbox> createState() => _MapaCorridaMapboxState();
}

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

class _MapaCorridaMapboxState extends State<MapaCorridaMapbox> {
  mb.MapboxMap? _map;
  bool _ready = false, _updating = false, _dirty = false;
  String? _erro;
  int _generation = 0;
  mb.Point get _center => mb.Point(
    coordinates: mb.Position(widget.posicao.longitude, widget.posicao.latitude),
  );

  @override
  void didUpdateWidget(covariant MapaCorridaMapbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.posicao != widget.posicao ||
        oldWidget.rota.length != widget.rota.length) {
      _atualizar();
    }
  }

  Future<void> _estiloPronto(int generation) async {
    final map = _map;
    if (map == null || !mounted || generation != _generation) return;
    _ready = false;
    try {
      await map.setStyleImportConfigProperty('basemap', 'lightPreset', 'night');
      await map.setStyleImportConfigProperty('basemap', 'theme', 'monochrome');
      await map.addSource(
        mb.GeoJsonSource(
          id: 'strider-route',
          data: jsonEncode(geometriaRotaMapbox(widget.rota)),
        ),
      );
      for (final entry in [(15.0, .12), (9.0, .35), (5.0, 1.0)].indexed) {
        await map.addLayer(
          mb.LineLayer(
            id: 'strider-route-${entry.$1}',
            sourceId: 'strider-route',
            slot: 'top',
            lineColor: 0xFF19A94D,
            lineWidth: entry.$2.$1,
            lineOpacity: entry.$2.$2,
            lineCap: mb.LineCap.ROUND,
            lineJoin: mb.LineJoin.ROUND,
            lineEmissiveStrength: 1,
          ),
        );
      }
      await map.addSource(
        mb.GeoJsonSource(
          id: 'strider-position',
          data: jsonEncode(_positionData()),
        ),
      );
      await map.addLayer(
        mb.CircleLayer(
          id: 'strider-position-dot',
          sourceId: 'strider-position',
          slot: 'top',
          circleRadius: 8,
          circleColor: 0xFF19A94D,
          circleStrokeColor: 0xFFFFFFFF,
          circleStrokeWidth: 2,
          circleEmissiveStrength: 1,
        ),
      );
      if (!mounted || generation != _generation) return;
      // Keep required Mapbox attribution above the recorder's bottom controls.
      final top = widget.preview
          ? 12.0
          : MediaQuery.paddingOf(context).top + 210;
      await map.logo.updateSettings(
        mb.LogoSettings(
          enabled: true,
          position: mb.OrnamentPosition.TOP_LEFT,
          marginLeft: 16,
          marginTop: top,
        ),
      );
      await map.attribution.updateSettings(
        mb.AttributionSettings(
          enabled: true,
          clickable: true,
          position: mb.OrnamentPosition.TOP_RIGHT,
          marginRight: 16,
          marginTop: top,
        ),
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _ready = true;
        _erro = null;
      });
      _atualizar();
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(
          () => _erro =
              'Não foi possível carregar o mapa. Verifique sua conexão e o token Mapbox.',
        );
      }
    }
  }

  Map<String, dynamic> _positionData() => {
    'type': 'Feature',
    'properties': <String, dynamic>{},
    'geometry': {
      'type': 'Point',
      'coordinates': [widget.posicao.longitude, widget.posicao.latitude],
    },
  };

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
          jsonEncode(_positionData()),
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
                mb.MbxEdgeInsets(top: 35, left: 25, bottom: 25, right: 25),
                0,
                0,
              )
            : mb.CameraOptions(
                center: _center,
                zoom: 16.5,
                pitch: widget.preview ? 0 : 45,
              );
        await map.easeTo(
          camera,
          mb.MapAnimationOptions(duration: 800, startDelay: 0),
        );
      }
    } catch (_) {
      // Losing the basemap must never interrupt recording, timing or saving.
      if (mounted && generation == _generation) {
        setState(
          () => _erro =
              'Mapa temporariamente indisponível. A gravação GPS continua.',
        );
      }
    } finally {
      _updating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ConfiguracaoMapbox.configurado) {
      return const _EstadoMapa(
        texto:
            'Mapa ainda não disponível.\nO GPS continua disponível para registrar seu treino.',
      );
    }
    final generation = _generation;
    return Stack(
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
            _map = map;
          },
          onStyleLoadedListener: (_) => unawaited(_estiloPronto(generation)),
          onMapLoadErrorListener: (_) {
            if (mounted && generation == _generation) {
              setState(
                () => _erro =
                    'Não foi possível carregar o mapa. Confira a conexão e o token Mapbox.',
              );
            }
          },
        ),
        if (!_ready || _erro != null)
          _EstadoMapa(
            texto: _erro ?? 'Carregando mapa Mapbox…',
            onRetry: _erro == null
                ? null
                : () => setState(() {
                    _generation++;
                    _ready = false;
                    _erro = null;
                    _map = null;
                  }),
          ),
      ],
    );
  }
}

class _EstadoMapa extends StatelessWidget {
  const _EstadoMapa({required this.texto, this.onRetry});
  final String texto;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF172823), Color(0xFF121215), Color(0xFF18181C)],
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
                color: Color(0xFF19A94D),
                size: 38,
              ),
              const SizedBox(height: 12),
              Text(
                texto,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              if (onRetry != null)
                TextButton(
                  onPressed: onRetry,
                  child: const Text('Tentar novamente'),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
