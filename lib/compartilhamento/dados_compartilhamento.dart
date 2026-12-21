import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../modelos/modalidade_atividade.dart';
import '../mapa/trechos_percurso.dart';

/// Adapta atividades locais e públicas sem inventar métricas ausentes.
class DadosCompartilhamento {
  DadosCompartilhamento(Map<String, dynamic> run) {
    final details = run['atividade'] is Map ? run['atividade'] as Map : run;
    km = numero(run['distanciaKm'] ?? run['km']) ?? 0;
    segundos = (numero(run['segundosTotais'] ?? run['seconds']) ?? 0).round();
    kcal = numero(details['kcal'] ?? run['kcal']);
    final modalidade = ModalidadeAtividade.doRegistro(run);
    final movimento = ModalidadeAtividade.segundosEmMovimento(run, segundos);
    ritmo = modalidade.ritmoOuVelocidade(km, movimento);
    rotuloRitmo = modalidade.usaVelocidade ? 'Velocidade' : 'Ritmo';
    titulo =
        (details['title'] ??
                run['caption'] ??
                (modalidade.pontuaCorrida ? 'Minha corrida' : modalidade.nome))
            .toString();
    for (final p in (run['rota'] as List? ?? []).whereType<Map>()) {
      final lat = numeroAssinado(p['lat']), lng = numeroAssinado(p['lng']);
      if (lat != null && lng != null && lat.abs() <= 90 && lng.abs() <= 180) {
        if (p[chaveInicioTrecho] == 1) inicios.add(coordenadas.length);
        coordenadas.add(Offset(lng, lat));
      }
    }
    if (coordenadas.isNotEmpty) {
      double? anterior;
      for (final p in coordenadas) {
        var x = p.dx;
        if (anterior != null) {
          while (x - anterior > 180) {
            x -= 360;
          }
          while (x - anterior < -180) {
            x += 360;
          }
        }
        anterior = x;
        final lat = p.dy.clamp(-85.0, 85.0) * math.pi / 180;
        pontos.add(
          Offset(x * math.pi / 180, -math.log(math.tan(math.pi / 4 + lat / 2))),
        );
      }
    } else {
      for (final p in (run['route'] as List? ?? []).whereType<Map>()) {
        final x = numeroAssinado(p['x']), y = numeroAssinado(p['y']);
        if (x != null && y != null) {
          if (p[chaveInicioTrecho] == 1) inicios.add(pontos.length);
          pontos.add(Offset(x, y));
        }
      }
    }
  }
  late final double km;
  late final int segundos;
  late final double? kcal;
  late final String titulo;
  final inicios = <int>{};
  final List<Offset> coordenadas = [];
  final List<Offset> pontos = [];
  static double? numeroAssinado(dynamic v) =>
      v is num && v.isFinite ? v.toDouble() : null;
  static double? numero(dynamic v) {
    final n = numeroAssinado(v);
    return n != null && n >= 0 ? n : null;
  }

  String get distancia => '${km.toStringAsFixed(2).replaceAll('.', ',')} km';
  late final String ritmo, rotuloRitmo;

  String get tempo => segundos >= 3600
      ? '${segundos ~/ 3600} h ${(segundos % 3600) ~/ 60} min ${segundos % 60} s'
      : '${segundos ~/ 60} min ${segundos % 60} s';
  String get calorias => kcal == null ? '—' : '${kcal!.round()} kcal';
}
