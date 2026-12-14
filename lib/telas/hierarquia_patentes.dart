import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';

import '../modelos/progressao_corrida.dart';
import '../ui/emblema_progressao.dart';
import '../ui/strider_ui.dart';

class AcessoGaleriaProgressao extends StatelessWidget {
  const AcessoGaleriaProgressao({
    super.key,
    required this.progressao,
    this.nome,
  });

  final ProgressaoCorrida progressao;
  final String? nome;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => HierarquiaPatentes(progressao: progressao, nome: nome),
      ),
    ),
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
    ),
    child: const Row(
      children: [
        Icon(Icons.shield_outlined, color: StriderUI.primary, size: 21),
        SizedBox(width: 10),
        Expanded(child: TextoStrider('Galeria de Patentes e Prestígios')),
        Icon(Icons.chevron_right, size: 18),
      ],
    ),
  );
}

class HierarquiaPatentes extends StatelessWidget {
  const HierarquiaPatentes({super.key, required this.progressao, this.nome});

  final ProgressaoCorrida progressao;
  final String? nome;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const TextoStrider('Patentes e Prestígios')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (nome case final corredor?) ...[
          Text(
            'Coleção de $corredor',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
        ],
        _SecaoGaleria(
          titulo: 'Patentes',
          cards: [
            for (final patente in PatenteCorrida.values)
              _ItemGaleria(
                nome: patente.nome,
                meta: switch (patente) {
                  PatenteCorrida.aspirante => 'Patente inicial',
                  PatenteCorrida.lenda => '1.000 km ou mais',
                  _ => '${patente.metaKm} km na jornada',
                },
                arte: EmblemaProgressao.patente(
                  patente,
                  tamanho: 64,
                  bloqueado: !progressao.conquistouPatente(patente),
                ),
                atual: progressao.patenteAtual == patente,
                estado: progressao.patenteAtual == patente
                    ? 'Patente Atual'
                    : progressao.conquistouPatente(patente)
                    ? 'Conquistada'
                    : 'Bloqueada',
              ),
          ],
          rodape: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProgressoRelevo(
                value: progressao.progresso,
                label: progressao.textoProgresso,
              ),
              const SizedBox(height: 6),
              Text(progressao.textoProgresso),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _SecaoGaleria(
          titulo: 'Prestígios',
          cards: [
            for (final (indice, metal) in ProgressaoCorrida.metais.indexed)
              _ItemGaleria(
                nome: metal,
                meta: 'Prestígio ${indice + 1}',
                estado: progressao.prestigio > indice
                    ? 'Conquistado'
                    : 'Bloqueado',
                atual: progressao.prestigio == indice + 1,
                arte: EmblemaProgressao.prestigio(
                  indice + 1,
                  tamanho: 64,
                  bloqueado: progressao.prestigio <= indice,
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _SecaoGaleria extends StatelessWidget {
  const _SecaoGaleria({required this.titulo, required this.cards, this.rodape});

  final String titulo;
  final List<Widget> cards;
  final Widget? rodape;

  @override
  Widget build(BuildContext context) => PremiumCard(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(titulo, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            const gap = 8.0;
            final colunas =
                box.maxWidth > 270 &&
                    MediaQuery.textScalerOf(context).scale(12) <= 16
                ? 3
                : 2;
            final largura = (box.maxWidth - (colunas - 1) * gap) / colunas;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              alignment: WrapAlignment.center,
              children: [
                for (final card in cards) SizedBox(width: largura, child: card),
              ],
            );
          },
        ),
        if (rodape case final progresso?) ...[
          const SizedBox(height: 16),
          progresso,
        ],
      ],
    ),
  );
}

class _ItemGaleria extends StatelessWidget {
  const _ItemGaleria({
    required this.nome,
    required this.meta,
    required this.arte,
    required this.atual,
    required this.estado,
  });

  final String nome, meta, estado;
  final Widget arte;
  final bool atual;

  @override
  Widget build(BuildContext context) => PremiumCard(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
    accent: atual ? const Color(0xFFBDBDBD) : const Color(0xFF585858),
    child: Column(
      children: [
        arte,
        const SizedBox(height: 4),
        Text(
          nome,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        Text(
          meta,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10, color: Colors.white70),
        ),
        const SizedBox(height: 4),
        Text(
          estado,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: atual ? StriderUI.activeText : Colors.white60,
          ),
        ),
      ],
    ),
  );
}
