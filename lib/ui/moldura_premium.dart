import 'dart:math' as math;
import 'package:flutter/material.dart';

class EstiloMoldura {
  const EstiloMoldura(this.id, this.nome, this.descricao, this.cores);
  final String id, nome, descricao;
  final List<Color> cores;

  static const catalogo = [
    EstiloMoldura('Padrao', 'Essencial Strider', 'Sua identidade de origem.', [
      Color(0xFF59616D),
      Color(0xFFB9C3CE),
    ]),
    EstiloMoldura(
      'Neon',
      'Velocidade Neon',
      'Ciano, rosa e rastros de velocidade.',
      [Color(0xFF42E8F5), Color(0xFFFF55BE)],
    ),
    EstiloMoldura(
      'Ouro',
      'Maratonista Ouro',
      'Metal reflexivo e louros de conquista.',
      [Color(0xFFFFD879), Color(0xFFAE7021)],
    ),
    EstiloMoldura(
      'Cyber',
      'Cyberpunk Sprint',
      'Segmentos técnicos e detalhes glitch.',
      [Color(0xFF42D9EA), Color(0xFFB383FF)],
    ),
    EstiloMoldura(
      'Fogo',
      'Chama do Asfalto',
      'Energia em vermelho, âmbar e laranja.',
      [Color(0xFFFF713D), Color(0xFFFFD367)],
    ),
    EstiloMoldura(
      'PRO1',
      'Moldura PRO',
      'Exclusividade e energia para atletas PRO.',
      [Color(0xFF9DCCF4), Color(0xFFF2F7FF)],
    ),
    EstiloMoldura(
      'PRO2',
      'Moldura ELITE',
      'Premium Gold/Neon da elite Strider.',
      [Color(0xFFFFD879), Color(0xFF42D9EA)],
    ),
    EstiloMoldura('Branco', 'Largada Polar', 'basica · coleção de corrida.', [
      Color(0xFFE7EDF5),
      Color(0xFF94A5BC),
    ]),
    EstiloMoldura('Verde', 'Verde Pista', 'basica · coleção de corrida.', [
      Color(0xFF19A94D),
      Color(0xFF7AFF98),
    ]),
    EstiloMoldura('Azul', 'Horizonte Azul', 'basica · coleção de corrida.', [
      Color(0xFF287DDF),
      Color(0xFF9BE8FF),
    ]),
    EstiloMoldura('Rosa', 'Ritmo Rosa', 'basica · coleção de corrida.', [
      Color(0xFFDE5F9B),
      Color(0xFFFFB1DA),
    ]),
    EstiloMoldura('Laranja', 'Laranja Urbano', 'basica · coleção de corrida.', [
      Color(0xFFDB612B),
      Color(0xFFFFBC76),
    ]),
    EstiloMoldura('Violeta', 'Volta Violeta', 'basica · coleção de corrida.', [
      Color(0xFF764EBB),
      Color(0xFFD0B6FF),
    ]),
    EstiloMoldura('Prata', 'Linha de Prata', 'basica · coleção de corrida.', [
      Color(0xFF74889D),
      Color(0xFFF4FAFF),
    ]),
    EstiloMoldura('Aqua', 'Pulso Aqua', 'especial · coleção de corrida.', [
      Color(0xFF07BEBC),
      Color(0xFFB0FFF4),
    ]),
    EstiloMoldura('Cromo', 'Cromo Noturno', 'especial · coleção de corrida.', [
      Color(0xFF5C6D86),
      Color(0xFFF2F7FF),
    ]),
    EstiloMoldura('Aurora', 'Aurora Runner', 'especial · coleção de corrida.', [
      Color(0xFF5CF5C4),
      Color(0xFFB567F3),
    ]),
    EstiloMoldura(
      'Eletrico',
      'Sprint Elétrico',
      'especial · coleção de corrida.',
      [Color(0xFF9AFF00), Color(0xFF00D1FF)],
    ),
    EstiloMoldura(
      'Oceano',
      'Oceano Profundo',
      'especial · coleção de corrida.',
      [Color(0xFF1240A0), Color(0xFF32E8EF)],
    ),
    EstiloMoldura(
      'Magenta',
      'Magenta Flash',
      'especial · coleção de corrida.',
      [Color(0xFFFF20C2), Color(0xFFA761FF)],
    ),
    EstiloMoldura('Rubi', 'Rubi da Vitória', 'rara · coleção de corrida.', [
      Color(0xFFBF173E),
      Color(0xFFFF8E99),
    ]),
    EstiloMoldura(
      'Titanio',
      'Titânio Endurance',
      'rara · coleção de corrida.',
      [Color(0xFF768092), Color(0xFFE9F6FF)],
    ),
    EstiloMoldura('Solar', 'Coroa Solar', 'rara · coleção de corrida.', [
      Color(0xFFFF8B18),
      Color(0xFFFFECAF),
    ]),
    EstiloMoldura('Obsidiana', 'Obsidiana Neon', 'rara · coleção de corrida.', [
      Color(0xFF5A3C78),
      Color(0xFFF581DB),
    ]),
    EstiloMoldura('Diamante', 'Diamante 42K', 'rara · coleção de corrida.', [
      Color(0xFF68BDDF),
      Color(0xFFFFFFFF),
    ]),
    EstiloMoldura(
      'PRO3',
      'Moldura LEGEND',
      'Rubi e asfalto para quem constrói um legado.',
      [Color(0xFFDF3158), Color(0xFFFF9B42)],
    ),
    EstiloMoldura(
      'Imortal',
      'Moldura Imortal',
      'Conquista permanente do Prestígio 5. Não está à venda.',
      [Color(0xFFFF285F), Color(0xFFE8F7FF)],
    ),
  ];

  static EstiloMoldura obter(String? id) =>
      catalogo.firstWhere((e) => e.id == id, orElse: () => catalogo.first);
}

/// A pintura ocupa somente a área externa ao retrato. Foto e emoji nunca
/// recebem máscara de cor nem são cobertos por folhas, rastros ou chamas.
class MolduraPremium extends StatelessWidget {
  const MolduraPremium({
    super.key,
    required this.child,
    required this.radius,
    this.id = 'Padrao',
    this.story = false,
    this.corPadrao = const Color(0xFF59616D),
  });
  final Widget child;
  final double radius;
  final String? id;
  final bool story;
  final Color corPadrao;

  double get margem => (radius * .26).clamp(5.0, 16.0);

  @override
  Widget build(BuildContext context) {
    final estilo = EstiloMoldura.obter(id);
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: (radius + margem) * 2,
        child: FittedBox(
          fit: BoxFit.contain,
          child: Container(
            width: (radius + margem) * 2,
            height: (radius + margem) * 2,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .5),
                  blurRadius: margem,
                  offset: Offset(0, margem * .4),
                ),
                if (estilo.id != 'Padrao' || story)
                  BoxShadow(
                    color:
                        (story ? const Color(0xFF19A94D) : estilo.cores.first)
                            .withValues(alpha: .18),
                    blurRadius: margem * 1.7,
                  ),
              ],
            ),
            child: CustomPaint(
              foregroundPainter: PintorMolduraPremium(
                id: estilo.id,
                margem: margem,
                story: story,
                corPadrao: corPadrao,
              ),
              child: Padding(
                padding: EdgeInsets.all(margem),
                child: ClipOval(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PintorMolduraPremium extends CustomPainter {
  const PintorMolduraPremium({
    required this.id,
    required this.margem,
    required this.story,
    required this.corPadrao,
  });
  final String id;
  final double margem;
  final bool story;
  final Color corPadrao;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    final face = outer - margem;
    final r = face + margem * .45;
    final width = margem * .33;
    final rect = Rect.fromCircle(center: center, radius: r);
    canvas.save();
    // Restrição geométrica adicional: nenhum efeito invade o rosto.
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: center, radius: outer)),
        Path()..addOval(Rect.fromCircle(center: center, radius: face)),
      ),
    );
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width + 2
      ..color = const Color(0xFF252A33);
    canvas.drawCircle(center, r, base);
    Paint ring(List<Color> colors) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(colors: colors).createShader(rect);
    switch (id) {
      case 'Neon':
        canvas.drawCircle(
          center,
          r,
          ring(const [Color(0xFF42E8F5), Color(0xFFFF55BE), Color(0xFF42E8F5)]),
        );
        for (var i = 0; i < 4; i++) {
          for (var trail = 0; trail < 3; trail++) {
            canvas.drawArc(
              Rect.fromCircle(center: center, radius: r + margem * .23),
              i * math.pi / 2 + trail * .14,
              .35 - trail * .06,
              false,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeCap = StrokeCap.round
                ..strokeWidth = width * .36
                ..color =
                    (i.isEven
                            ? const Color(0xFF42E8F5)
                            : const Color(0xFFFF55BE))
                        .withValues(alpha: .9 - trail * .25),
            );
          }
        }
      case 'Ouro':
        canvas.drawCircle(
          center,
          r,
          ring(const [
            Color(0xFF8B551A),
            Color(0xFFFFE3A0),
            Color(0xFFFFFFE0),
            Color(0xFFD39B3B),
            Color(0xFF8B551A),
            Color(0xFFFFE3A0),
            Color(0xFF8B551A),
          ]),
        );
        for (final side in [-1, 1]) {
          for (var i = 0; i < 7; i++) {
            final angle = math.pi / 2 + side * (.28 + i * .22);
            canvas.save();
            canvas.translate(
              center.dx + math.cos(angle) * (r + margem * .22),
              center.dy + math.sin(angle) * (r + margem * .22),
            );
            canvas.rotate(angle + side * .65);
            final leaf = Path()
              ..moveTo(-margem * .26, 0)
              ..quadraticBezierTo(0, -margem * .32, margem * .26, 0)
              ..quadraticBezierTo(0, margem * .32, -margem * .26, 0);
            canvas.drawPath(
              leaf,
              Paint()
                ..color = i.isEven
                    ? const Color(0xFFFFE7A3)
                    : const Color(0xFFC18B32),
            );
            canvas.restore();
          }
        }
      case 'Cyber':
        for (var i = 0; i < 12; i++) {
          final angle = i * math.pi / 6;
          final color = i % 3 == 0
              ? const Color(0xFFB383FF)
              : const Color(0xFF42D9EA);
          canvas.drawArc(
            rect,
            angle + .065,
            math.pi / 6 - .13,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = width
              ..color = color,
          );
          final a = Offset(math.cos(angle), math.sin(angle));
          canvas.drawLine(
            center + a * (r + width),
            center + a * (r + margem * .38),
            Paint()
              ..color = color.withValues(alpha: .65)
              ..strokeWidth = 1,
          );
        }
        for (final angle in [-math.pi / 4, 3 * math.pi / 4]) {
          canvas.drawArc(
            Rect.fromCircle(center: center, radius: r + margem * .3),
            angle,
            .21,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = width * .5
              ..color = const Color(0xFFFF55BE),
          );
        }
      case 'Fogo':
        const colors = [
          Color(0xFFFF4938),
          Color(0xFFFFAF38),
          Color(0xFFFFF1A8),
          Color(0xFFFF713D),
          Color(0xFFFF4938),
        ];
        canvas.drawCircle(center, r, ring(colors));
        for (var i = 0; i < 16; i++) {
          final a = i * math.pi / 8;
          canvas.save();
          canvas.translate(center.dx, center.dy);
          canvas.rotate(a);
          final flame = Path()
            ..moveTo(r, -width * .7)
            ..quadraticBezierTo(r + margem * .15, -width, outer - 1.5, 0)
            ..quadraticBezierTo(r + margem * .22, width * .85, r, width * .7)
            ..close();
          canvas.drawPath(
            flame,
            Paint()
              ..shader = const LinearGradient(
                colors: [Color(0xFFFF713D), Color(0xFFFFE49A)],
              ).createShader(Rect.fromLTRB(r, -width, outer, width)),
          );
          canvas.restore();
        }
      case 'PRO1':
      case 'PRO2':
      case 'Imortal':
      case 'PRO3':
        final gold = id == 'PRO2';
        final colors = id == 'Imortal'
            ? const [
                Color(0xFF980F3B),
                Color(0xFFFF285F),
                Color(0xFFE8F7FF),
                Color(0xFF980F3B),
              ]
            : id == 'PRO3'
            ? const [
                Color(0xFFDF3158),
                Color(0xFFFF9B42),
                Color(0xFFFFE5B8),
                Color(0xFFDF3158),
              ]
            : gold
            ? const [
                Color(0xFFFFD879),
                Color(0xFFFFF0C7),
                Color(0xFF42D9EA),
                Color(0xFFC98D32),
                Color(0xFFFFD879),
              ]
            : const [
                Color(0xFF8EADCD),
                Color(0xFFF2F7FF),
                Color(0xFF42D9EA),
                Color(0xFF8EADCD),
              ];
        canvas.drawCircle(center, r, ring(colors));
        for (var i = 0; i < 8; i++) {
          final angle = i * math.pi / 4;
          canvas.save();
          canvas.translate(center.dx, center.dy);
          canvas.rotate(angle);
          final badge = Path()
            ..moveTo(r + margem * .16, 0)
            ..lineTo(r + margem * .3, -width * .5)
            ..lineTo(outer - 1, 0)
            ..lineTo(r + margem * .3, width * .5)
            ..close();
          canvas.drawPath(
            badge,
            Paint()..color = i.isEven ? colors.first : colors[2],
          );
          canvas.restore();
        }
      default:
        final style = EstiloMoldura.obter(id);
        if (id != 'Padrao') {
          canvas.drawCircle(
            center,
            r,
            ring([...style.cores, style.cores.first]),
          );
          for (var i = 0; i < 6; i++) {
            canvas.drawArc(
              Rect.fromCircle(center: center, radius: r + margem * .27),
              i * math.pi / 3,
              .23,
              false,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = width * .45
                ..color = style.cores[i % style.cores.length].withValues(
                  alpha: .7,
                ),
            );
          }
          break;
        }
        canvas.drawCircle(
          center,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.5, width * .65)
            ..color = corPadrao,
        );
    }
    if (story) {
      canvas.drawCircle(
        center,
        outer - 1.2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..shader = const SweepGradient(
            colors: [
              Color(0xFF19A94D),
              Color(0xFF42D9EA),
              Color(0xFFFFC86B),
              Color(0xFF19A94D),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: outer)),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PintorMolduraPremium oldDelegate) =>
      oldDelegate.id != id ||
      oldDelegate.margem != margem ||
      oldDelegate.story != story ||
      oldDelegate.corPadrao != corPadrao;
}
