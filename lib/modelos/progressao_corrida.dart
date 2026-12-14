enum PatenteCorrida {
  aspirante('Aspirante', 0),
  corredor('Corredor', 100),
  pro('PRO', 200),
  elite('Elite', 500),
  lenda('Lenda / Strider', 1000);

  const PatenteCorrida(this.nome, this.metaKm);

  final String nome;
  final int metaKm;
}

/// Lifetime distance is immutable history; prestige resets only the journey's
/// baseline. Subscription PRO/ELITE is independent from these running ranks.
class ProgressaoCorrida {
  const ProgressaoCorrida({
    required this.kmCarreira,
    this.prestigio = 0,
    this.kmBase = 0,
  });
  final double kmCarreira, kmBase;
  final int prestigio;
  factory ProgressaoCorrida.fromMap(Map<String, dynamic> data) =>
      ProgressaoCorrida(
        kmCarreira: (data['kmTotal'] as num?)?.toDouble() ?? 0,
        kmBase: (data['prestigioBaseKm'] as num?)?.toDouble() ?? 0,
        prestigio: (data['prestigio'] as num?)?.toInt() ?? 0,
      );
  double get kmJornada => (kmCarreira - kmBase).clamp(0, double.infinity);
  PatenteCorrida get patenteAtual =>
      PatenteCorrida.values.lastWhere((p) => kmJornada >= p.metaKm);

  bool conquistouPatente(PatenteCorrida patente) =>
      prestigio > 0 || kmJornada >= patente.metaKm;

  String get patente => patenteAtual.nome;

  PatenteCorrida get _proxima =>
      PatenteCorrida.values[(patenteAtual.index + 1).clamp(
        0,
        PatenteCorrida.values.length - 1,
      )];
  String get proximaPatente => _proxima.nome;
  String get textoProgresso => kmJornada >= 1000
      ? 'Patente máxima desta jornada'
      : '${kmJornada.toStringAsFixed(1)} / ${proximoMarco.toInt()} km para a patente $proximaPatente';
  double get inicioFaixa => patenteAtual.metaKm.toDouble();
  double get proximoMarco => _proxima.metaKm.toDouble();
  double get progresso => kmJornada >= 1000
      ? 1
      : ((kmJornada - inicioFaixa) / (proximoMarco - inicioFaixa)).clamp(0, 1);
  bool get podePrestigiar => prestigio < 5 && kmJornada >= 1000;
  static const metais = ['Bronze', 'Prata', 'Ouro', 'Platina', 'Rubi'];

  String get metal => prestigio >= 1 && prestigio <= metais.length
      ? metais[prestigio - 1]
      : 'Sem prestígio';
}
