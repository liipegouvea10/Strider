import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../l10n/texto_strider.dart';
import 'strider_ui.dart';
import 'cores_strider.dart';

class StriderBotaoCorrida extends StatelessWidget {
  const StriderBotaoCorrida({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 68,
    child: FloatingActionButton(
      tooltip: mensagemStrider(context, 'Iniciar atividade GPS'),
      onPressed: onPressed,
      shape: const CircleBorder(),
      backgroundColor: verdeStrider,
      foregroundColor: Colors.black,
      elevation: 0,
      highlightElevation: 0,
      hoverElevation: 0,
      focusElevation: 0,
      splashColor: Colors.black26,
      child: Ink(
        width: 68,
        height: 68,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: gradienteVerde,
        ),
        child: const Center(
          child: FaIcon(FontAwesomeIcons.personRunning, size: 30),
        ),
      ),
    ),
  );
}

/// Três destinos de cada lado e espaço exclusivo para o FAB de corrida.
class StriderBottomBar extends StatelessWidget {
  const StriderBottomBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.contadores = const {},
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Map<int, int> contadores;

  @override
  Widget build(BuildContext context) => BottomAppBar(
    color: StriderUI.cardGradient.colors.last,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    shadowColor: Colors.transparent,
    shape: const CircularNotchedRectangle(),
    notchMargin: 8,
    padding: const EdgeInsets.symmetric(horizontal: 4),
    height: 80 + (MediaQuery.textScalerOf(context).scale(12) - 12),
    child: Row(
      children: [
        _destination(context, 0, 'Início', Icons.grid_view_rounded),
        _destination(context, 1, 'Feed', Icons.dynamic_feed_outlined),
        _destination(context, 2, 'Duelos', Icons.bolt_outlined),
        const SizedBox(width: 82),
        _destination(context, 3, 'Ranking', Icons.leaderboard_outlined),
        _destination(context, 4, 'Clãs', Icons.groups_outlined),
        _destination(context, 5, 'Perfil', Icons.person_outline),
      ],
    ),
  );

  Widget _destination(
    BuildContext context,
    int index,
    String destino,
    IconData icon,
  ) {
    final label = mensagemStrider(context, destino);
    final selected = selectedIndex == index;
    final total = contadores[index] ?? 0;
    final color = selected ? StriderUI.activeText : StriderUI.secondary;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        value: total > 0
            ? mensagemStrider(
                context,
                total == 1 ? '{count} novidade' : '{count} novidades',
                {'count': total},
              )
            : null,
        onTap: () => onDestinationSelected(index),
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: InkWell(
            onTap: () => onDestinationSelected(index),
            borderRadius: BorderRadius.circular(16),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 6),
                decoration: BoxDecoration(
                  color: selected
                      ? StriderUI.selectedSurface
                      : Colors.transparent,
                  border: Border.all(
                    color: verdeStrider.withValues(
                      alpha: selected ? .26 : 0,
                    ),
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Badge(
                      isLabelVisible: total > 0,
                      backgroundColor: StriderUI.primary,
                      textColor: const Color(0xFF000000),
                      textStyle: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                      label: Text('$total'),
                      child: Icon(icon, color: color, size: 24),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: TextStyle(
                          color: color,
                          fontSize: 10,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
