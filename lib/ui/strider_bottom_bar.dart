import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'strider_ui.dart';

class StriderBotaoCorrida extends StatelessWidget {
  const StriderBotaoCorrida({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 68,
    child: FloatingActionButton(
      tooltip: 'Iniciar atividade GPS',
      onPressed: onPressed,
      shape: const CircleBorder(),
      backgroundColor: StriderUI.green,
      foregroundColor: Colors.black,
      elevation: 6,
      highlightElevation: 8,
      child: const FaIcon(FontAwesomeIcons.personRunning, size: 30),
    ),
  );
}

/// Três destinos de cada lado e espaço exclusivo para o FAB de corrida.
class StriderBottomBar extends StatelessWidget {
  const StriderBottomBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) => BottomAppBar(
    color: StriderUI.surface,
    surfaceTintColor: Colors.transparent,
    elevation: 8,
    shadowColor: Colors.black54,
    shape: const CircularNotchedRectangle(),
    notchMargin: 8,
    padding: const EdgeInsets.symmetric(horizontal: 4),
    height: 80 + (MediaQuery.textScalerOf(context).scale(12) - 12),
    child: Row(
      children: [
        _destination(0, 'Início', Icons.grid_view_rounded),
        _destination(1, 'Feed', Icons.dynamic_feed_outlined),
        _destination(2, 'Duelos', Icons.bolt_outlined),
        const SizedBox(width: 82),
        _destination(3, 'Ranking', Icons.leaderboard_outlined),
        _destination(4, 'Clãs', Icons.groups_outlined),
        _destination(5, 'Perfil', Icons.person_outline),
      ],
    ),
  );

  Widget _destination(int index, String label, IconData icon) {
    final selected = selectedIndex == index;
    final color = selected ? StriderUI.green : const Color(0xFF9699A2);
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        onTap: () => onDestinationSelected(index),
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: InkWell(
            onTap: () => onDestinationSelected(index),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: color, size: 24),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
