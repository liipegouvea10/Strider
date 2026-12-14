import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'tela_molduras.dart';
import 'tela_conquistas.dart';

class GaleriaConquistas extends StatefulWidget {
  const GaleriaConquistas({
    super.key,
    required this.visitante,
    this.onEquipar,
    this.localTrofeus,
  });
  final List<Map<String, dynamic>>? localTrofeus;
  final bool visitante;
  final Future<void> Function()? onEquipar;
  @override
  State<GaleriaConquistas> createState() => _GaleriaConquistasState();
}

class _GaleriaConquistasState extends State<GaleriaConquistas> {
  bool molduras = true;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        children: [
          ChoiceChip(
            avatar: const Icon(Icons.filter_frames_outlined, size: 18),
            label: const TextoStrider('Molduras'),
            selected: molduras,
            onSelected: (_) => setState(() => molduras = true),
          ),
          ChoiceChip(
            avatar: const Icon(Icons.emoji_events_outlined, size: 18),
            label: const TextoStrider('Troféus'),
            selected: !molduras,
            onSelected: (_) => setState(() => molduras = false),
          ),
        ],
      ),
      const SizedBox(height: 16),
      if (molduras)
        TelaMolduras(embutida: true, onEquipar: widget.onEquipar)
      else
        TelaConquistas(
          embedded: true,
          visitante: widget.visitante,
          localItems: widget.localTrofeus,
        ),
    ],
  );
}
