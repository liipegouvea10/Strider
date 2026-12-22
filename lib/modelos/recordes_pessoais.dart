import 'package:geolocator/geolocator.dart';

import 'modalidade_atividade.dart';

class EsforcoRp {
  const EsforcoRp(this.metros, this.ms, this.inicio, this.fim);

  final int metros, ms;
  final double inicio, fim;

  Map<String, num> toMap() => {
    'distance_m': metros,
    'elapsed_ms': ms,
    'start_index': inicio,
    'end_index': fim,
  };

  static const distancias = [400, 1000, 5000, 10000];

  static List<EsforcoRp> ler(Object? dados) => [
    for (final m in (dados is List ? dados : const []).whereType<Map>())
      if (distancias.contains(m['distance_m']) &&
          m['elapsed_ms'] is num &&
          m['elapsed_ms'] > 0)
        EsforcoRp(
          (m['distance_m'] as num).toInt(),
          (m['elapsed_ms'] as num).toInt(),
          (m['start_index'] as num?)?.toDouble() ?? 0,
          (m['end_index'] as num?)?.toDouble() ?? 0,
        ),
  ];
}

typedef _Ponto = ({double lat, double lng, int ms, int indice});
typedef RecordeAtingido = ({EsforcoRp marca, int anteriorMs});

/// A diferença de tempo é linear entre dois pontos. O mínimo de uma janela de
/// distância fixa ocorre quando uma das duas pontas coincide com um ponto.
List<EsforcoRp> melhoresEsforcos(List<Map<String, double>> rota) {
  final melhores = <int, EsforcoRp>{};
  final pontos = <_Ponto>[];
  final acumuladas = <double>[];

  void comparar(int metros, double ms, double inicio, double fim) {
    final tempo = ms.round();
    if (tempo <= 0 || metros * 3600 > tempo * 22) return;
    final anterior = melhores[metros];
    if (anterior == null || tempo < anterior.ms) {
      melhores[metros] = EsforcoRp(metros, tempo, inicio, fim);
    }
  }

  void avaliarTrecho() {
    if (pontos.length < 2) return;
    for (final metros in EsforcoRp.distancias) {
      if (acumuladas.last < metros) break;
      var fim = 1;
      var inicio = 0;
      for (var i = 0; i < pontos.length; i++) {
        final destino = acumuladas[i] + metros;
        if (destino <= acumuladas.last) {
          while (acumuladas[fim] < destino) {
            fim++;
          }
          final a = pontos[fim - 1], b = pontos[fim];
          final fracao =
              (destino - acumuladas[fim - 1]) /
              (acumuladas[fim] - acumuladas[fim - 1]);
          comparar(
            metros,
            a.ms + (b.ms - a.ms) * fracao - pontos[i].ms,
            pontos[i].indice.toDouble(),
            a.indice + fracao,
          );
        }
        final origem = acumuladas[i] - metros;
        if (origem >= 0) {
          while (acumuladas[inicio + 1] < origem) {
            inicio++;
          }
          final a = pontos[inicio], b = pontos[inicio + 1];
          final fracao =
              (origem - acumuladas[inicio]) /
              (acumuladas[inicio + 1] - acumuladas[inicio]);
          comparar(
            metros,
            pontos[i].ms - (a.ms + (b.ms - a.ms) * fracao),
            a.indice + fracao,
            pontos[i].indice.toDouble(),
          );
        }
      }
    }
  }

  for (final (indice, ponto) in rota.indexed) {
    final lat = ponto['lat'], lng = ponto['lng'], ms = ponto['t_ms'];
    final valido =
        lat != null &&
        lng != null &&
        ms != null &&
        lat.isFinite &&
        lng.isFinite &&
        ms.isFinite &&
        lat.abs() <= 90 &&
        lng.abs() <= 180;
    final ultimo = pontos.lastOrNull;
    final quebra =
        !valido ||
        ponto['segment_start'] == 1 ||
        (ultimo != null && (ms <= ultimo.ms || ms - ultimo.ms > 30000));
    if (quebra) {
      avaliarTrecho();
      pontos.clear();
      acumuladas.clear();
    }
    if (!valido) continue;
    if (pontos.isEmpty) {
      pontos.add((lat: lat, lng: lng, ms: ms.toInt(), indice: indice));
      acumuladas.add(0);
      continue;
    }
    final anterior = pontos.last;
    final distancia = Geolocator.distanceBetween(
      anterior.lat,
      anterior.lng,
      lat,
      lng,
    );
    if (distancia <= 0) continue;
    if (distancia * 3600 > (ms - anterior.ms) * 45) {
      avaliarTrecho();
      pontos.clear();
      acumuladas.clear();
    }
    acumuladas.add(pontos.isEmpty ? 0 : acumuladas.last + distancia);
    pontos.add((lat: lat, lng: lng, ms: ms.toInt(), indice: indice));
  }
  avaliarTrecho();
  return [
    for (final metros in EsforcoRp.distancias)
      if (melhores[metros] case final marca?) marca,
  ];
}

List<EsforcoRp> esforcosDaAtividade(Map atividade) => EsforcoRp.ler(
  (atividade['atividade'] as Map? ?? atividade)['best_efforts'],
);

List<RecordeAtingido> recordesDaAtividade(
  List<Map<String, dynamic>> historico,
  String id,
) {
  final atual = historico.where((a) => a['id'] == id).firstOrNull;
  if (atual == null) return [];
  final data = DateTime.tryParse(atual['data'] as String? ?? '');
  if (data == null) return [];
  final anteriores = <int, int>{};
  for (final item in historico) {
    final outraData = DateTime.tryParse(item['data'] as String? ?? '');
    if (outraData == null ||
        !outraData.isBefore(data) ||
        item['_oculta'] == true ||
        ModalidadeAtividade.doRegistro(item).usaVelocidade) {
      continue;
    }
    for (final marca in esforcosDaAtividade(item)) {
      final antiga = anteriores[marca.metros];
      if (antiga == null || marca.ms < antiga) {
        anteriores[marca.metros] = marca.ms;
      }
    }
  }
  return [
    for (final marca in esforcosDaAtividade(atual))
      if (anteriores[marca.metros] case final anterior?
          when marca.ms < anterior)
        (marca: marca, anteriorMs: anterior),
  ];
}

String distanciaRp(int metros) =>
    metros < 1000 ? '$metros m' : '${metros ~/ 1000} km';

String ritmoRp(EsforcoRp marca) =>
    '${tempoRp((marca.ms * 1000 / marca.metros).round())} /km';

String tempoRp(int ms) {
  final s = (ms / 1000).round();
  final minutos = s ~/ 60;
  final segundos = (s % 60).toString().padLeft(2, '0');
  if (minutos < 60) return '$minutos:$segundos';
  return '${minutos ~/ 60}:${(minutos % 60).toString().padLeft(2, '0')}:$segundos';
}
