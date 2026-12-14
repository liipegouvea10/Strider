import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';

import '../modelos/progressao_corrida.dart';
import 'emblema_progressao.dart';
import 'strider_ui.dart';

Future<void> celebrarProgressao(
  BuildContext context, {
  required ProgressaoCorrida progresso,
  bool novoPrestigio = false,
}) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: const Color(0xFF181818),
  builder: (sheet) {
    final patente = progresso.patenteAtual;
    final ouro = novoPrestigio || patente == PatenteCorrida.lenda;
    final titulo = novoPrestigio ? progresso.metal : patente.nome;
    const tamanho = 176.0;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  radius: .85,
                  colors: [
                    (ouro ? StriderUI.emphasis : StriderUI.primary).withValues(
                      alpha: .16,
                    ),
                    Colors.transparent,
                  ],
                ),
              ),
              child: Center(
                child: novoPrestigio
                    ? EmblemaProgressao.prestigio(
                        progresso.prestigio,
                        tamanho: tamanho,
                      )
                    : EmblemaProgressao.patente(patente, tamanho: tamanho),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              novoPrestigio
                  ? 'PRESTÍGIO ${progresso.prestigio}'
                  : patente == PatenteCorrida.lenda
                  ? 'PATENTE MÁXIMA'
                  : 'NOVA PATENTE',
              textAlign: TextAlign.center,
              style: Theme.of(sheet).textTheme.titleMedium,
            ),
            Text(
              titulo.toUpperCase(),
              textAlign: TextAlign.center,
              style: StriderUI.number.copyWith(
                color: ouro ? StriderUI.emphasis : StriderUI.primary,
                fontSize: 40,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${(novoPrestigio ? progresso.kmCarreira : progresso.kmJornada).toStringAsFixed(1).replaceAll('.', ',')} km ${novoPrestigio ? 'de carreira' : 'na jornada'}',
              textAlign: TextAlign.center,
            ),
            if (novoPrestigio) ...[
              const SizedBox(height: 4),
              Text(
                progresso.prestigio == 5
                    ? 'Prestígio máximo'
                    : 'Nova jornada como Aspirante',
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(sheet),
              child: const TextoStrider('Continuar'),
            ),
          ],
        ),
      ),
    );
  },
);
