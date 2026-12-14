import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../modelos/progressao_corrida.dart';
import 'strider_ui.dart';
import 'estrelas_prestigio.dart';
import 'feedback_strider.dart';
import '../telas/hierarquia_patentes.dart';

class PainelPatente extends StatelessWidget {
  const PainelPatente({
    super.key,
    required this.progressao,
    required this.corridas,
    required this.onPrestigio,
    this.ocupado = false,
    this.onAbrir,
  });
  final VoidCallback? onAbrir;
  final ProgressaoCorrida progressao;
  final int corridas;
  final VoidCallback onPrestigio;
  final bool ocupado;
  @override
  Widget build(BuildContext context) => ToqueStrider(
    onTap: onAbrir,
    radius: 24,
    child: PremiumCard(
      corredor: true,
      accent: StriderUI.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (onAbrir != null)
            const Align(
              alignment: Alignment.centerRight,
              child: Icon(Icons.chevron_right, size: 18),
            ),
          const TextoStrider(
            'SUA PATENTE',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 10,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            mensagemStrider(context, progressao.patente).toUpperCase(),
            style: const TextStyle(
              fontFamily: StriderUI.font,
              fontFeatures: [FontFeature.tabularFigures()],
              color: StriderUI.primary,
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
                  mensagemStrider(context, 'Prestígio {level} · {metal}', {
                    'level': progressao.prestigio,
                    'metal': mensagemStrider(context, progressao.metal),
                  }),
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          ProgressoRelevo(
            value: progressao.progresso,
            height: 10,
            label: rotuloProgressoPatente(context, progressao),
          ),
          const SizedBox(height: 10),
          Text(
            rotuloProgressoPatente(context, progressao),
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
            mensagemStrider(
              context,
              '{km} km de carreira · histórico preservado',
              {'km': progressao.kmCarreira.toStringAsFixed(1)},
            ),
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
          if (progressao.podePrestigiar) ...[
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: ocupado ? null : onPrestigio,
                icon: const Icon(Icons.stars_rounded),
                label: TextoStrider(ocupado ? 'AGUARDE…' : 'Ativar Prestígio'),
              ),
            ),
          ],
          if (progressao.prestigio == 5) ...[
            const SizedBox(height: 16),
            const TextoStrider(
              'PRESTÍGIO MÁXIMO · ESTRELAS DE RUBI',
              style: TextStyle(
                color: Color(0xFF969696),
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Divider(color: Colors.white24),
          AcessoGaleriaProgressao(progressao: progressao),
        ],
      ),
    ),
  );
}

String rotuloProgressoPatente(
  BuildContext context,
  ProgressaoCorrida progresso,
) => progresso.kmJornada >= 1000
    ? mensagemStrider(context, 'Patente máxima desta jornada')
    : mensagemStrider(
        context,
        '{current} / {target} km para a patente {rank}',
        {
          'current': progresso.kmJornada.toStringAsFixed(1),
          'target': progresso.proximoMarco.toInt(),
          'rank': mensagemStrider(context, progresso.proximaPatente),
        },
      );
