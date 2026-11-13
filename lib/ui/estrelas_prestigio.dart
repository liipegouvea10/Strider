import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

class EstrelasPrestigio extends StatelessWidget {
  const EstrelasPrestigio({
    super.key,
    required this.prestigio,
    this.tamanho = 14,
  });
  final int prestigio;
  final double tamanho;
  @override
  Widget build(BuildContext context) {
    final count = prestigio.clamp(0, 5);
    if (count == 0) return const SizedBox.shrink();
    final color = switch (count) {
      1 => const Color(0xFFD19158),
      2 => const Color(0xFFC9D7E5),
      3 => const Color(0xFFFFD374),
      4 => const Color(0xFFB0EEE7),
      _ => const Color(0xFFFF3C68),
    };
    Widget stars = DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF141418),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: .22), blurRadius: 8),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(
            count,
            (_) => Icon(Icons.star_rounded, color: color, size: tamanho),
          ),
        ),
      ),
    );
    if (count == 5 && !MediaQuery.disableAnimationsOf(context)) {
      stars = stars
          .animate(onPlay: (c) => c.repeat())
          .shimmer(
            duration: const Duration(seconds: 3),
            color: const Color(0xFFFFDCE4),
          );
    }
    return Semantics(
      label:
          'Prestígio $count · ${count == 5
              ? '5 estrelas de Rubi'
              : count == 4
              ? 'Platina'
              : count == 3
              ? 'Ouro'
              : count == 2
              ? 'Prata'
              : 'Bronze'}',
      child: RepaintBoundary(child: stars),
    );
  }
}
