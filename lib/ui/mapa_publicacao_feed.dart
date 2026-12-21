import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../mapa/configuracao_mapbox.dart';
import '../mapa/mapa_corrida_mapbox.dart';
import '../mapa/snapshot_percurso.dart';
import '../mapa/trechos_percurso.dart';
import '../l10n/texto_strider.dart';

class MapaPublicacaoFeed extends StatefulWidget {
  const MapaPublicacaoFeed({
    super.key,
    required this.rota,
    required this.onAbrir,
    this.fallback,
  });

  final List<LatLng> rota;
  final VoidCallback onAbrir;
  final Widget? fallback;

  @override
  State<MapaPublicacaoFeed> createState() => _MapaPublicacaoFeedState();
}

class _MapaPublicacaoFeedState extends State<MapaPublicacaoFeed> {
  static const _largura = 480.0;
  static const _altura = 288.0;
  static final _cache = <String, Future<Uint8List?>>{};

  Future<Uint8List?>? _imagem;

  @override
  void initState() {
    super.initState();
    _imagem = _carregar();
  }

  @override
  void didUpdateWidget(covariant MapaPublicacaoFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(widget.rota, oldWidget.rota) ||
        !setEquals(
          iniciosDosTrechos(widget.rota),
          iniciosDosTrechos(oldWidget.rota),
        )) {
      _imagem = _carregar();
    }
  }

  Future<Uint8List?>? _carregar() {
    if (kIsWeb ||
        !ConfiguracaoMapbox.configurado ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return null;
    }

    final rota = widget.rota;
    final inicios = iniciosDosTrechos(rota);
    final coordenadas = rota
        .map((p) => '${p.latitude},${p.longitude}')
        .join(';');
    final chave = '$coordenadas|${inicios.join(',')}';
    final existente = _cache.remove(chave);
    if (existente != null) return _cache[chave] = existente;
    if (_cache.length >= 12) _cache.remove(_cache.keys.first);

    late final Future<Uint8List?> imagem;
    imagem =
        snapshotPercurso(
          rota.map((p) => Offset(p.longitude, p.latitude)).toList(),
          largura: _largura,
          altura: _altura,
          densidade: 1.5,
          estilo: 'mapbox://styles/mapbox/satellite-streets-v12',
          mostrarMarcadores: true,
          inicios: inicios,
        ).then<Uint8List?>(
          (bytes) => bytes,
          onError: (Object erro, StackTrace pilha) {
            if (identical(_cache[chave], imagem)) _cache.remove(chave);
            return null;
          },
        );
    return _cache[chave] = imagem;
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: AspectRatio(
      aspectRatio: _largura / _altura,
      child: Semantics(
        button: true,
        label: mensagemStrider(context, 'Abrir mapa da atividade'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onAbrir,
          child: FutureBuilder<Uint8List?>(
            key: ObjectKey(_imagem),
            future: _imagem,
            builder: (context, snapshot) {
              final imagem = snapshot.data;
              if (imagem != null) {
                return Image.memory(
                  imagem,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const ColoredBox(
                  color: Color(0xFF141A17),
                  child: Center(
                    child: SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                );
              }
              final fallback =
                  widget.fallback ??
                  const ColoredBox(
                    color: Color(0xFF141A17),
                    child: Center(child: TextoStrider('Mapa indisponível')),
                  );
              if (_imagem == null) return fallback;
              return IgnorePointer(
                child: MapaCorridaMapbox(
                  posicao: widget.rota.first,
                  rota: widget.rota,
                  preview: true,
                  preencherAltura: true,
                  fallbackPrevia: fallback,
                  recarregarPrevia: false,
                  trechoVisivel: true,
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}
