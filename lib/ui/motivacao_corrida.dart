import 'package:strider/modelos/modalidade_atividade.dart';

import 'package:flutter/material.dart';
import 'package:strider/l10n/texto_strider.dart';

String mensagemMotivacaoCorrida(
  BuildContext context,
  List<Map<String, dynamic>> historico,
  String idSalvo,
  DateTime agora,
) {
  const incentivo = 'Mais uma corrida concluída. Cada passo conta!';
  final corridas = historico.where(
    (corrida) => ModalidadeAtividade.doRegistro(corrida).pontuaCorrida,
  );
  final corridaSalva = corridas.where((r) => r['id'] == idSalvo).firstOrNull;
  if (corridaSalva == null) return mensagemStrider(context, incentivo);
  if (corridas.length == 1) {
    return mensagemStrider(
      context,
      'Sua primeira corrida no Strider. Parabéns pelo primeiro passo!',
    );
  }

  final inicio = _segundaDaSemana(agora.toLocal());
  final fim = DateTime(inicio.year, inicio.month, inicio.day + 7);
  bool nestaSemana(Map<String, dynamic> corrida) {
    final data = corrida['data'];
    final local = data is String ? DateTime.tryParse(data)?.toLocal() : null;
    return local != null && !local.isBefore(inicio) && local.isBefore(fim);
  }

  if (!nestaSemana(corridaSalva)) return mensagemStrider(context, incentivo);
  final quantidade = corridas.where(nestaSemana).length;
  const frases = [
    'Já são {count} corridas nesta semana. Cada uma conta!',
    'Você já correu {count} vezes nesta semana. Siga no seu ritmo!',
    '{count} corridas nesta semana. Sua dedicação dá pra ver!',
  ];
  final frase = switch (quantidade) {
    1 => 'Primeira corrida da semana concluída. Bom começo!',
    2 => 'Duas corridas nesta semana. Você está ganhando ritmo!',
    3 => 'Já são {count} corridas nesta semana.\nBoa consistência!',
    _ => frases[(quantidade - 4) % frases.length],
  };
  return mensagemStrider(context, frase, {'count': quantidade});
}

DateTime _segundaDaSemana(DateTime dia) =>
    DateTime(dia.year, dia.month, dia.day - dia.weekday + DateTime.monday);
