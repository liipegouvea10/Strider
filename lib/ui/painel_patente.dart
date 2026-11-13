import 'package:flutter/material.dart';
import '../modelos/progressao_corrida.dart';
import 'strider_ui.dart';
import 'estrelas_prestigio.dart';

class PainelPatente extends StatelessWidget {
  const PainelPatente({
    super.key,
    required this.progressao,
    required this.corridas,
    required this.onPrestigio,
    this.ocupado = false,
  });
  final ProgressaoCorrida progressao;
  final int corridas;
  final VoidCallback onPrestigio;
  final bool ocupado;
  @override
  Widget build(BuildContext context) => PremiumCard(
    accent: StriderUI.green,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'SUA PATENTE',
          style: TextStyle(
            color: Colors.white54,
            fontSize: 10,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          progressao.patente.toUpperCase(),
          style: const TextStyle(
            color: StriderUI.green,
            fontSize: 25,
            fontWeight: FontWeight.w900,
          ),
        ),
        if (progressao.prestigio > 0) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              EstrelasPrestigio(prestigio: progressao.prestigio),
              Text(
                'Prestígio ${progressao.prestigio} · ${progressao.metal}',
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        LinearProgressIndicator(
          value: progressao.progresso,
          minHeight: 7,
          borderRadius: BorderRadius.circular(8),
        ),
        const SizedBox(height: 10),
        Text(
          progressao.kmJornada >= 1000
              ? 'Patente máxima desta jornada'
              : '${progressao.kmJornada.toStringAsFixed(1)} / ${progressao.proximoMarco.toInt()} km para a próxima patente',
          style: const TextStyle(color: Colors.white60, fontSize: 11),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 28,
          runSpacing: 18,
          children: [
            Metrica(progressao.kmJornada.toStringAsFixed(1), 'km da jornada'),
            Metrica('$corridas', 'corridas'),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          '${progressao.kmCarreira.toStringAsFixed(1)} km de carreira · histórico preservado',
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
        if (progressao.podePrestigiar) ...[
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: ocupado ? null : onPrestigio,
              icon: const Icon(Icons.stars_rounded),
              label: Text(ocupado ? 'AGUARDE…' : 'Ativar Prestígio'),
            ),
          ),
        ],
        if (progressao.prestigio == 5) ...[
          const SizedBox(height: 16),
          const Text(
            'PRESTÍGIO MÁXIMO · MOLDURA IMORTAL',
            style: TextStyle(
              color: Color(0xFFFF6B91),
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ],
    ),
  );
}
