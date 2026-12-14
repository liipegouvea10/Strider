import 'package:flutter/material.dart';
import 'strider_ui.dart';

const limiteIntegrantesClan = 20;
const avisoClanLotado =
    'Grupo fechado — limite máximo de 20 participantes atingido (sem vagas disponíveis).';

class LotacaoClan {
  const LotacaoClan(this.membros);
  factory LotacaoClan.fromMap(Map<String, dynamic> clan) => LotacaoClan(
    clan['members'] is num ? (clan['members'] as num).toInt() : null,
  );
  final int? membros;
  bool get conhecida => membros != null && membros! >= 0;
  bool get cheio => conhecida && membros! >= limiteIntegrantesClan;
  bool get podeEntrar => conhecida && !cheio;
  String get texto => cheio
      ? '$membros/$limiteIntegrantesClan • Grupo Lotado'
      : '${conhecida ? membros : '—'}/$limiteIntegrantesClan membros';
}

class LotacaoClanTexto extends StatelessWidget {
  const LotacaoClanTexto({
    super.key,
    required this.clan,
    this.compacto = false,
  });
  final Map<String, dynamic> clan;
  final bool compacto;
  @override
  Widget build(BuildContext context) {
    final lotacao = LotacaoClan.fromMap(clan);
    return Text(
      lotacao.texto,
      style: TextStyle(
        fontFamily: StriderUI.font,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w700,
        fontSize: compacto ? 13 : 20,
        color: lotacao.cheio ? StriderUI.emphasis : StriderUI.primary,
      ),
    );
  }
}

class AvisoClanLotado extends StatelessWidget {
  const AvisoClanLotado({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 10),
    child: Text(
      avisoClanLotado,
      style: TextStyle(color: StriderUI.emphasis, fontSize: 12),
    ),
  );
}
