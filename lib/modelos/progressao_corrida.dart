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
  String get patente => kmJornada >= 1000
      ? 'Lenda / Strider'
      : kmJornada >= 500
      ? 'Elite'
      : kmJornada >= 200
      ? 'PRO'
      : kmJornada >= 100
      ? 'Corredor'
      : 'Aspirante';
  double get inicioFaixa => kmJornada >= 1000
      ? 1000
      : kmJornada >= 500
      ? 500
      : kmJornada >= 200
      ? 200
      : kmJornada >= 100
      ? 100
      : 0;
  double get proximoMarco => kmJornada >= 500
      ? 1000
      : kmJornada >= 200
      ? 500
      : kmJornada >= 100
      ? 200
      : 100;
  double get progresso => kmJornada >= 1000
      ? 1
      : ((kmJornada - inicioFaixa) / (proximoMarco - inicioFaixa)).clamp(0, 1);
  bool get podePrestigiar => prestigio < 5 && kmJornada >= 1000;
  String get metal => switch (prestigio) {
    1 => 'Bronze',
    2 => 'Prata',
    3 => 'Ouro',
    4 => 'Platina',
    5 => 'Rubi',
    _ => 'Sem prestígio',
  };
}
