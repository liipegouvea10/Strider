import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../ui/strider_ui.dart';
import 'tela_planos.dart';
import 'tela_molduras.dart';

class TelaStore extends StatelessWidget {
  const TelaStore({super.key, this.onPlanilhas});
  final VoidCallback? onPlanilhas;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const TextoStrider('Loja Strider')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        for (final item in [
          (
            Icons.workspace_premium_outlined,
            'Planos',
            'PRO 1 • PRO 2',
            const TelaPlanos(),
          ),
          (
            Icons.auto_awesome,
            'Pacote de Molduras',
            '6 exclusivas · Compra única',
            const TelaMolduras(exclusivas: true),
          ),
          (
            Icons.flag_outlined,
            'Molduras de Conquista',
            'Desbloqueie por distância',
            const TelaMolduras(),
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: PremiumCard(
              padding: EdgeInsets.zero,
              accent: StriderUI.emphasis,
              child: ListTile(
                leading: Icon(item.$1, color: StriderUI.emphasis),
                title: TextoStrider(item.$2),
                subtitle: TextoStrider(item.$3),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => item.$4),
                ),
              ),
            ),
          ),
        if (onPlanilhas != null)
          PremiumCard(
            padding: EdgeInsets.zero,
            accent: StriderUI.emphasis,
            child: ListTile(
              leading: const Icon(
                Icons.calendar_month_outlined,
                color: StriderUI.emphasis,
              ),
              title: const TextoStrider('Planilhas Strider'),
              subtitle: const TextoStrider(
                'Treinos guiados · Compra única ou PRO 2',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: onPlanilhas,
            ),
          ),
      ],
    ),
  );
}
