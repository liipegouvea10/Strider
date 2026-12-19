import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'feedback_strider.dart' show reduzirAnimacoes;

part 'moldura_movimento.dart';
part 'moldura_pintor.dart';

enum EfeitoMoldura { corrente, aura, chamas, cristais }

class EstiloMoldura {
  const EstiloMoldura(
    this.id,
    this.nome, {
    this.km,
    this.principal = Colors.transparent,
    this.luz = Colors.transparent,
    this.sombra = Colors.transparent,
    this.efeito = EfeitoMoldura.corrente,
  });

  final String id, nome;
  final int? km;
  final Color principal, luz, sombra;
  final EfeitoMoldura efeito;

  bool get exclusiva => id.startsWith('paid_');
  static const catalogo = [
    EstiloMoldura('Padrao', 'Sem moldura'),
    EstiloMoldura(
      '5km',
      '5 km',
      km: 5,
      principal: Color(0xFF20D978),
      luz: Color(0xFFADFFD1),
      sombra: Color(0xFF126445),
    ),
    EstiloMoldura(
      '10km',
      '10 km',
      km: 10,
      principal: Color(0xFF18C9CE),
      luz: Color(0xFFB4FFF8),
      sombra: Color(0xFF146479),
    ),
    EstiloMoldura(
      '50km',
      '50 km',
      km: 50,
      efeito: EfeitoMoldura.aura,
      principal: Color(0xFF508EFF),
      luz: Color(0xFFB8DFFF),
      sombra: Color(0xFF232C99),
    ),
    EstiloMoldura(
      '100km',
      '100 km',
      km: 100,
      efeito: EfeitoMoldura.chamas,
      principal: Color(0xFFE8813F),
      luz: Color(0xFFFFD99F),
      sombra: Color(0xFF8A3A23),
    ),
    EstiloMoldura(
      '200km',
      '200 km',
      km: 200,
      efeito: EfeitoMoldura.aura,
      principal: Color(0xFF9D67EF),
      luz: Color(0xFFD6BCFF),
      sombra: Color(0xFF50329C),
    ),
    EstiloMoldura(
      '500km',
      '500 km',
      km: 500,
      efeito: EfeitoMoldura.chamas,
      principal: Color(0xFFFF4D60),
      luz: Color(0xFFFFBD99),
      sombra: Color(0xFF922034),
    ),
    EstiloMoldura(
      '1000km',
      '1.000 km',
      km: 1000,
      efeito: EfeitoMoldura.cristais,
      principal: Color(0xFFF0B84F),
      luz: Color(0xFFFFF5CC),
      sombra: Color(0xFF82501D),
    ),
    EstiloMoldura(
      'paid_neon_cyber',
      'Aura neon',
      efeito: EfeitoMoldura.aura,
      principal: Color(0xFFF454C2),
      luz: Color(0xFFF9CAFF),
      sombra: Color(0xFF793FE6),
    ),
    EstiloMoldura(
      'paid_fogo',
      'Fogo dourado',
      efeito: EfeitoMoldura.chamas,
      principal: Color(0xFFEB9C47),
      luz: Color(0xFFFFE4A8),
      sombra: Color(0xFFB14E20),
    ),
    EstiloMoldura(
      'paid_elite',
      'Elite',
      efeito: EfeitoMoldura.cristais,
      principal: Color(0xFFBCD9DE),
      luz: Color(0xFFFFF5DC),
      sombra: Color(0xFF567788),
    ),
    EstiloMoldura(
      'paid_royal_blue',
      'Royal Blue',
      efeito: EfeitoMoldura.corrente,
      principal: Color(0xFF5D76FF),
      luz: Color(0xFFCCD7FF),
      sombra: Color(0xFF3545A5),
    ),
    EstiloMoldura(
      'paid_aurora',
      'Aurora',
      efeito: EfeitoMoldura.aura,
      principal: Color(0xFF4DE3B3),
      luz: Color(0xFFB9FFD4),
      sombra: Color(0xFF9173FA),
    ),
    EstiloMoldura(
      'paid_stealth',
      'Stealth',
      efeito: EfeitoMoldura.corrente,
      principal: Color(0xFF8295AB),
      luz: Color(0xFFD9E4F1),
      sombra: Color(0xFF394754),
    ),
  ];

  bool liberada(num distancia, bool pacote) =>
      exclusiva ? pacote : distancia >= (km ?? 0);

  static EstiloMoldura obter(String? id) =>
      catalogo.firstWhere((e) => e.id == id, orElse: () => catalogo.first);
}

class MolduraPremium extends StatelessWidget {
  const MolduraPremium({
    super.key,
    required this.child,
    required this.radius,
    this.id = 'Padrao',
    this.estiloPersonalizado,
    this.animada = true,
    this.story = false,
    this.corPadrao = Colors.grey,
  });

  final Widget child;
  final double radius;
  final String? id;
  final EstiloMoldura? estiloPersonalizado;
  final bool animada, story;
  final Color corPadrao;

  @override
  Widget build(BuildContext context) {
    final estilo = estiloPersonalizado ?? EstiloMoldura.obter(id);
    final lado = radius * 2;
    final temMoldura = estilo.id != 'Padrao';
    final relogio =
        temMoldura &&
            animada &&
            ModalRoute.isCurrentOf(context) != false &&
            TickerMode.valuesOf(context).enabled &&
            !reduzirAnimacoes(context)
        ? context.dependOnInheritedWidgetOfExactType<_EscopoMolduras>()?.relogio
        : null;
    return SizedBox.square(
      dimension: lado,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final diametro = constraints.biggest.shortestSide;
          final margem = (diametro * .14).clamp(2.0, 18.0);
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (temMoldura)
                Positioned(
                  width: diametro + margem * 2,
                  height: diametro + margem * 2,
                  child: IgnorePointer(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: PreferenciaMovimentoMolduras.atual,
                      builder: (_, animada, _) => RepaintBoundary(
                        child: CustomPaint(
                          painter: _PintorMoldura(
                            estilo,
                            animada ? relogio : null,
                            diametro,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              SizedBox.square(
                dimension: diametro,
                child: ClipOval(child: child),
              ),
              if (story)
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: SizedBox.square(dimension: diametro),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
