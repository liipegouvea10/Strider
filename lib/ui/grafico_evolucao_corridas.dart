import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/texto_strider.dart';
import 'card_corrida.dart' show paceFeed, tempoFeed;
import 'cores_strider.dart';
import 'strider_ui.dart';

enum MetricaEvolucao { distancia, ritmo, tempo, corridas }

class FaixaEvolucao {
  FaixaEvolucao(this.inicio, this.fim, this.corridas);
  final DateTime inicio, fim;
  final List<Map<String, dynamic>> corridas;

  late final double km = corridas.fold(
    0,
    (total, r) => total + _positivo(r['distanciaKm']),
  );
  late final int segundos = corridas.fold(
    0,
    (total, r) => total + _positivo(r['segundosTotais']).toInt(),
  );
  late final corridasComRitmo = corridas.where(
    (r) =>
        _positivo(r['distanciaKm']) > 0 && _positivo(r['segundosTotais']) > 0,
  );
  late final double kmComRitmo = corridasComRitmo.fold<double>(
    0,
    (total, r) => total + _positivo(r['distanciaKm']),
  );
  late final double segundosComRitmo = corridasComRitmo.fold<double>(
    0,
    (total, r) => total + _positivo(r['segundosTotais']),
  );

  static double _positivo(Object? valor) =>
      valor is num && valor.isFinite && valor > 0 ? valor.toDouble() : 0;

  double? valor(MetricaEvolucao metrica) => switch (metrica) {
    MetricaEvolucao.distancia => km,
    MetricaEvolucao.ritmo =>
      kmComRitmo > 0 ? segundosComRitmo / kmComRitmo : null,
    MetricaEvolucao.tempo => segundos / 60,
    MetricaEvolucao.corridas => corridas.length.toDouble(),
  };
}

List<FaixaEvolucao> agruparEvolucao(
  List<Map<String, dynamic>> corridas, {
  required DateTime inicio,
  required DateTime fim,
  required bool mensal,
}) {
  final passo = mensal ? 7 : 1;
  final grupos = <int, List<Map<String, dynamic>>>{};
  final primeiroDia = DateTime.utc(inicio.year, inicio.month, inicio.day);
  for (final corrida in corridas) {
    final data = DateTime.tryParse('${corrida['data']}')?.toLocal();
    if (data == null || data.isBefore(inicio) || !data.isBefore(fim)) continue;
    final dia = DateTime.utc(data.year, data.month, data.day);
    (grupos[dia.difference(primeiroDia).inDays ~/ passo] ??= []).add(corrida);
  }
  DateTime data(int dias) =>
      DateTime(inicio.year, inicio.month, inicio.day + dias);
  return [
    for (var i = 0; data(i * passo).isBefore(fim); i++)
      FaixaEvolucao(
        data(i * passo),
        data((i + 1) * passo).isBefore(fim) ? data((i + 1) * passo) : fim,
        grupos[i] ?? const [],
      ),
  ];
}

class GraficoEvolucaoCorridas extends StatelessWidget {
  const GraficoEvolucaoCorridas({
    super.key,
    required this.faixas,
    required this.mensal,
    required this.hoje,
    required this.metrica,
    required this.selecao,
    required this.onMetrica,
    required this.onSelecionar,
  });

  final List<FaixaEvolucao> faixas;
  final bool mensal;
  final DateTime hoje;
  final MetricaEvolucao metrica;
  final int? selecao;
  final ValueChanged<MetricaEvolucao> onMetrica;
  final ValueChanged<int?> onSelecionar;

  bool get _ritmo => metrica == MetricaEvolucao.ritmo;

  String _rotulo(MetricaEvolucao item) => switch (item) {
    MetricaEvolucao.distancia => 'Distância',
    MetricaEvolucao.ritmo => 'Ritmo',
    MetricaEvolucao.tempo => 'Tempo',
    MetricaEvolucao.corridas => 'Corridas',
  };

  String _numero(BuildContext context, double value, {int casas = 1}) {
    final idioma = IdiomaInterface.de(context).languageCode;
    return NumberFormat.decimalPatternDigits(
      locale: idioma,
      decimalDigits: casas,
    ).format(value);
  }

  String _valor(BuildContext context, double? value) {
    if (value == null) return '—';
    return switch (metrica) {
      MetricaEvolucao.distancia => '${_numero(context, value)} km',
      MetricaEvolucao.ritmo => '${paceFeed(1, value)}/km',
      MetricaEvolucao.tempo => tempoFeed(value * 60),
      MetricaEvolucao.corridas => _numero(
        context,
        value,
        casas: value == value.round() ? 0 : 1,
      ),
    };
  }

  String _eixo(BuildContext context, double value) => _ritmo
      ? paceFeed(1, value)
      : _numero(
          context,
          value,
          casas: value == value.round()
              ? 0
              : value < .1
              ? 2
              : 1,
        );

  String _intervalo(
    BuildContext context,
    FaixaEvolucao faixa, {
    bool curto = false,
  }) {
    final local = MaterialLocalizations.of(context);
    final ultimo = DateTime(faixa.fim.year, faixa.fim.month, faixa.fim.day - 1);
    if (!mensal) {
      return curto
          ? mensagemStrider(
              context,
              [
                'Seg',
                'Ter',
                'Qua',
                'Qui',
                'Sex',
                'Sáb',
                'Dom',
              ][faixa.inicio.weekday - 1],
            )
          : local.formatShortMonthDay(faixa.inicio);
    }
    if (curto) {
      return faixa.inicio.day == ultimo.day
          ? '${ultimo.day}'
          : '${faixa.inicio.day}–${ultimo.day}';
    }
    return faixa.inicio.day == ultimo.day
        ? local.formatShortMonthDay(ultimo)
        : '${faixa.inicio.day}–${local.formatShortMonthDay(ultimo)}';
  }

  double? _media(List<double?> valores) {
    if (_ritmo) {
      final km = faixas.fold<double>(0, (s, faixa) => s + faixa.kmComRitmo);
      return km == 0
          ? null
          : faixas.fold<double>(0, (s, faixa) => s + faixa.segundosComRitmo) /
                km;
    }
    final iniciadas = faixas
        .where((faixa) => !faixa.inicio.isAfter(hoje))
        .length;
    return iniciadas == 0
        ? null
        : valores.take(iniciadas).fold<double>(0, (s, v) => s + (v ?? 0)) /
              iniciadas;
  }

  (double, double) _limites(List<double> valores) {
    if (_ritmo && valores.isNotEmpty) {
      final menor = valores.reduce(math.min);
      final maior = valores.reduce(math.max);
      final passo = math.max(30.0, ((maior - menor) / 120).ceil() * 30.0);
      final base = math.max(0.0, (menor / passo).floor() * passo);
      final teto = math.max(base + passo * 2, (maior / passo).ceil() * passo);
      return (base, teto == maior ? teto + passo : teto);
    }
    final maior = valores.fold<double>(0, math.max);
    if (maior == 0) return _ritmo ? (0, 120) : (0, 2);
    final alvo = maior / 2;
    final potencia = math
        .pow(10, (math.log(alvo) / math.ln10).floor())
        .toDouble();
    final passo = [1, 2, 2.5, 3, 4, 5, 6, 8, 10]
        .map((f) => f * potencia)
        .firstWhere((v) => v >= alvo, orElse: () => 10 * potencia);
    final inteiro =
        metrica == MetricaEvolucao.corridas || metrica == MetricaEvolucao.tempo;
    return (0, (inteiro ? passo.ceilToDouble() : passo) * 2);
  }

  @override
  Widget build(BuildContext context) {
    if (faixas.isEmpty) return const SizedBox.shrink();
    final valores = faixas.map((faixa) => faixa.valor(metrica)).toList();
    final positivos = valores.whereType<double>().toList();
    final temDados = positivos.any((v) => v > 0);
    final media = temDados ? _media(valores) : null;
    final (minimo, maximo) = _limites(positivos);
    final faixa = selecao != null ? faixas[selecao!] : null;
    final local = MaterialLocalizations.of(context);
    final rotuloMedia = media == null
        ? null
        : mensagemStrider(context, 'Média · {valor}', {
            'valor': _valor(context, media),
          });
    final unidade = switch (metrica) {
      MetricaEvolucao.distancia => 'km',
      MetricaEvolucao.ritmo => 'min/km',
      MetricaEvolucao.tempo => 'min',
      MetricaEvolucao.corridas => mensagemStrider(context, 'Corridas'),
    };
    const secundario = TextStyle(color: Colors.white60, fontSize: 11);
    return PremiumCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextoStrider(
            mensal ? 'Evolução do mês' : 'Evolução da semana',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            mensal
                ? local.formatMonthYear(faixas.first.inicio)
                : local.formatShortMonthDay(faixas.first.inicio),
            style: secundario,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              for (final item in MetricaEvolucao.values)
                ChoiceChip(
                  selected: item == metrica,
                  showCheckmark: false,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                  label: TextoStrider(
                    _rotulo(item),
                    style: TextStyle(
                      color: item == metrica ? verdeStrider : Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  side: BorderSide(
                    color: item == metrica
                        ? const Color(0xFF26764B)
                        : Colors.transparent,
                  ),
                  selectedColor: const Color(0xFF123223),
                  backgroundColor: const Color(0xFF242424),
                  onSelected: (_) => onMetrica(item),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(unidade, style: secundario),
          const SizedBox(height: 7),
          SizedBox(
            height: 135,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: _ritmo ? 47 : 36,
                  child: temDados
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final tick in [
                              maximo,
                              (minimo + maximo) / 2,
                              minimo,
                            ])
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _eixo(context, tick),
                                  style: secundario,
                                ),
                              ),
                          ],
                        )
                      : null,
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final passo = box.maxWidth / faixas.length;
                      void arrastar(double x) => onSelecionar(
                        (x / passo).floor().clamp(0, faixas.length - 1),
                      );
                      return GestureDetector(
                        excludeFromSemantics: true,
                        behavior: HitTestBehavior.translucent,
                        onHorizontalDragStart: (e) =>
                            arrastar(e.localPosition.dx),
                        onHorizontalDragUpdate: (e) =>
                            arrastar(e.localPosition.dx),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CustomPaint(
                              painter: _PintorEvolucao(
                                valores: valores,
                                media: media,
                                minimo: minimo,
                                maximo: maximo,
                                selecao: selecao,
                                linha: _ritmo,
                              ),
                            ),
                            if (!temDados)
                              const Center(
                                child: TextoStrider(
                                  'Sem dados para esta métrica',
                                  style: secundario,
                                ),
                              ),
                            if (rotuloMedia != null)
                              Positioned(
                                right: 2,
                                top:
                                    (_yEvolucao(
                                              box.maxHeight,
                                              media!,
                                              minimo,
                                              maximo,
                                            ) -
                                            20)
                                        .clamp(0.0, box.maxHeight - 30),
                                child: IgnorePointer(
                                  child: Container(
                                    constraints: BoxConstraints(
                                      maxWidth: box.maxWidth * .68,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF242726),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: const Color(0xFF3B413E),
                                      ),
                                    ),
                                    child: Text(
                                      rotuloMedia,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFFD1D5D2),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final (i, periodo) in faixas.indexed)
                                  Expanded(
                                    child: Semantics(
                                      button: true,
                                      selected: selecao == i,
                                      label:
                                          '${_intervalo(context, periodo)} · ${_valor(context, valores[i])}',
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => onSelecionar(
                                          i == selecao ? null : i,
                                        ),
                                        child: const SizedBox.expand(),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.only(left: _ritmo ? 47 : 36, top: 5),
            child: Row(
              children: [
                for (final (i, periodo) in faixas.indexed)
                  Expanded(
                    child: GestureDetector(
                      excludeFromSemantics: true,
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelecionar(i == selecao ? null : i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _intervalo(context, periodo, curto: true),
                            style: secundario.copyWith(
                              color: i == selecao
                                  ? verdeStrider
                                  : Colors.white60,
                              fontWeight: i == selecao
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFF202522),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.only(left: 11, right: 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    color: verdeStrider,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: faixa == null
                          ? const TextoStrider(
                              'Toque em um período para ver as corridas',
                              style: secundario,
                            )
                          : Text(
                              '${_intervalo(context, faixa)} · ${_valor(context, faixa.valor(metrica))} · '
                              '${mensagemStrider(context, faixa.corridas.length == 1 ? '{total} corrida' : '{total} corridas', {'total': faixa.corridas.length})}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                    ),
                  ),
                  if (faixa != null)
                    IconButton(
                      tooltip: mensagemStrider(context, 'Limpar seleção'),
                      onPressed: () => onSelecionar(null),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class GraficoDistanciaSemanal extends StatelessWidget {
  const GraficoDistanciaSemanal({super.key, required this.semanas});

  final List<FaixaEvolucao> semanas;

  @override
  Widget build(BuildContext context) {
    final valores = [for (final semana in semanas) semana.km];
    final maior = valores.fold<double>(0, math.max);
    final teto = maior == 0 ? 1.0 : maior.ceilToDouble();
    final local = MaterialLocalizations.of(context);
    final formatoKm = NumberFormat.decimalPatternDigits(
      locale: IdiomaInterface.de(context).languageCode,
      decimalDigits: 1,
    );
    const rotulo = TextStyle(fontSize: 11, color: StriderUI.secondary);
    return Semantics(
      container: true,
      label: [
        mensagemStrider(context, 'Últimas 8 semanas'),
        for (final (i, semana) in semanas.indexed)
          '${local.formatShortMonthDay(semana.inicio)}: ${formatoKm.format(valores[i])} km',
      ].join('. '),
      child: ExcludeSemantics(
        child: Column(
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextoStrider('Últimas 8 semanas', style: rotulo),
                Text('km', style: rotulo),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 65,
              child: CustomPaint(
                painter: _PintorEvolucao(
                  valores: valores,
                  minimo: 0,
                  maximo: teto,
                  selecao: semanas.length - 1,
                  linha: false,
                  media: null,
                ),
                child: const SizedBox.expand(),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final semana in [
                  semanas.first,
                  semanas[semanas.length ~/ 2],
                  semanas.last,
                ])
                  Text(local.formatShortMonthDay(semana.inicio), style: rotulo),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

double _yEvolucao(double altura, double valor, double minimo, double maximo) =>
    altura -
    6 -
    (altura - 12) * ((valor - minimo) / (maximo - minimo)).clamp(0.0, 1.0);

class _PintorEvolucao extends CustomPainter {
  const _PintorEvolucao({
    required this.valores,
    required this.media,
    required this.minimo,
    required this.maximo,
    required this.selecao,
    required this.linha,
  });
  final List<double?> valores;
  final double? media;
  final double minimo, maximo;
  final int? selecao;
  final bool linha;

  void _pontilhado(Canvas canvas, Offset de, Offset ate, Color cor) {
    final delta = ate - de;
    final comprimento = delta.distance;
    if (comprimento == 0) return;
    final direcao = delta / comprimento;
    final tinta = Paint()
      ..color = cor
      ..strokeWidth = 1;
    for (var i = 0.0; i < comprimento; i += 9) {
      canvas.drawLine(
        de + direcao * i,
        de + direcao * math.min(i + 5, comprimento),
        tinta,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || valores.isEmpty) return;
    final passo = size.width / valores.length;
    double y(double valor) => _yEvolucao(size.height, valor, minimo, maximo);
    double x(int indice) => (indice + .5) * passo;
    final base = y(minimo);
    for (final eixo in [minimo, (minimo + maximo) / 2, maximo]) {
      canvas.drawLine(
        Offset(0, y(eixo)),
        Offset(size.width, y(eixo)),
        Paint()
          ..color = const Color(0xFF303332)
          ..strokeWidth = .7,
      );
    }
    if (selecao case final indice?) {
      _pontilhado(
        canvas,
        Offset(x(indice), 0),
        Offset(x(indice), base),
        const Color(0xFF3B9B65),
      );
    }
    if (linha) {
      Offset? anterior;
      for (final (i, valor) in valores.indexed) {
        if (valor == null) {
          anterior = null;
          continue;
        }
        final ponto = Offset(x(i), y(valor));
        if (anterior != null) {
          canvas.drawLine(
            anterior,
            ponto,
            Paint()
              ..color = verdeStrider
              ..strokeCap = StrokeCap.round
              ..strokeWidth = 2,
          );
        }
        canvas.drawCircle(
          ponto,
          i == selecao ? 5 : 3,
          Paint()..color = verdeStrider,
        );
        anterior = ponto;
      }
    } else {
      for (final (i, valor) in valores.indexed) {
        if (valor == null || valor <= 0) continue;
        final meia = math.min(12.0, passo * .29);
        final barra = RRect.fromRectAndCorners(
          Rect.fromLTRB(x(i) - meia, y(valor), x(i) + meia, base),
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
        );
        if (i == selecao) {
          canvas.drawRRect(
            barra,
            Paint()
              ..color = verdeStrider.withValues(alpha: .22)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
          );
        }
        canvas.drawRRect(
          barra,
          Paint()
            ..color = i == selecao ? verdeStrider : const Color(0xFF256142),
        );
      }
    }
    if (media case final valor?) {
      _pontilhado(
        canvas,
        Offset(0, y(valor)),
        Offset(size.width, y(valor)),
        const Color(0xFFA5B0A9),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PintorEvolucao old) =>
      valores != old.valores ||
      media != old.media ||
      minimo != old.minimo ||
      maximo != old.maximo ||
      selecao != old.selecao ||
      linha != old.linha;
}
