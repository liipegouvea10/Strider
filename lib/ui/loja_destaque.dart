import 'package:flutter/material.dart';
import 'strider_ui.dart';

class IconeLojaDestaque extends StatelessWidget {
  const IconeLojaDestaque({super.key, required this.onPressed});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Loja Strider',
    onPressed: onPressed,
    icon: Badge(
      backgroundColor: StriderUI.amber,
      smallSize: 7,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: StriderUI.amber.withValues(alpha: .18),
              blurRadius: 14,
            ),
          ],
        ),
        child: const Icon(
          Icons.shopping_bag_outlined,
          color: StriderUI.amber,
          size: 23,
        ),
      ),
    ),
  );
}

class BannerLojaStrider extends StatelessWidget {
  const BannerLojaStrider({super.key, required this.onPressed});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => PremiumCard(
    accent: StriderUI.amber,
    gradientColors: const [
      Color(0xFF303226),
      Color(0xFF202B29),
      Color(0xFF17191F),
    ],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.shopping_bag_rounded, color: StriderUI.amber, size: 28),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Loja Strider',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ),
            Icon(Icons.auto_awesome, color: StriderUI.amber, size: 19),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'Personalize seu perfil com molduras exclusivas',
          style: TextStyle(color: Colors.white70, height: 1.5),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: onPressed,
            style: FilledButton.styleFrom(backgroundColor: StriderUI.amber),
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            label: const Text('Acessar Loja'),
          ),
        ),
      ],
    ),
  );
}
