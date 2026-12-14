import 'package:flutter/material.dart';

class EstiloMoldura {
  const EstiloMoldura(this.id, this.nome, this.raio, {this.km});
  final String id, nome;
  final double raio;
  final int? km;
  bool get exclusiva => id.startsWith('paid_');
  String get asset => 'assets/frames/frame_$id.png';
  double get fracaoFoto => id == 'Padrao' ? 1 : (raio + .018) * 2;
  static const catalogo = [
    EstiloMoldura('Padrao', 'Sem moldura', .5),
    EstiloMoldura('5km', '5 km', .325, km: 5),
    EstiloMoldura('10km', '10 km', .330, km: 10),
    EstiloMoldura('50km', '50 km', .317, km: 50),
    EstiloMoldura('100km', '100 km', .333, km: 100),
    EstiloMoldura('200km', '200 km', .314, km: 200),
    EstiloMoldura('500km', '500 km', .315, km: 500),
    EstiloMoldura('1000km', '1.000 km', .325, km: 1000),
    EstiloMoldura('paid_neon_cyber', 'Neon Cyber', .306),
    EstiloMoldura('paid_fogo', 'Fogo', .327),
    EstiloMoldura('paid_elite', 'Elite', .328),
    EstiloMoldura('paid_royal_blue', 'Royal Blue', .320),
    EstiloMoldura('paid_aurora', 'Aurora', .327),
    EstiloMoldura('paid_stealth', 'Stealth', .323),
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
    this.story = false,
    this.corPadrao = Colors.grey,
  });
  final Widget child;
  final double radius;
  final String? id;
  final bool story;
  final Color corPadrao;
  @override
  Widget build(BuildContext context) {
    final m = EstiloMoldura.obter(id);
    final lado = radius * 2;
    return SizedBox.square(
      dimension: lado,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.square(
            dimension: lado * m.fracaoFoto,
            child: ClipOval(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox.square(dimension: lado, child: child),
              ),
            ),
          ),
          if (m.id != 'Padrao')
            IgnorePointer(
              child: Image.asset(
                m.asset,
                width: lado,
                height: lado,
                cacheWidth: (lado * MediaQuery.devicePixelRatioOf(context) * 2)
                    .ceil(),
                excludeFromSemantics: true,
              ),
            ),
          if (story)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: SizedBox.square(dimension: lado),
              ),
            ),
        ],
      ),
    );
  }
}
