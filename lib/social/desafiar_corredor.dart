import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../servico_feed.dart';
import '../servico_social.dart';
import '../telas/telas_social.dart';
import '../ui/strider_ui.dart';
import '../ui/aviso_duelo.dart';
import '../telas/historico_duelos.dart';

Future<String?> desafiarCorredor(
  BuildContext context, {
  required String id,
  required String nome,
  ServicoFeed? service,
}) async {
  final duelo = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) =>
        _ConviteDireto(id: id, nome: nome, service: service ?? ServicoFeed()),
  );
  if (duelo != null && context.mounted) {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => TelaDuelo(id: duelo)),
    );
  }
  return duelo;
}

class _ConviteDireto extends StatefulWidget {
  const _ConviteDireto({
    required this.id,
    required this.nome,
    required this.service,
  });
  final String id, nome;
  final ServicoFeed service;
  @override
  State<_ConviteDireto> createState() => _ConviteDiretoState();
}

class _ConviteDiretoState extends State<_ConviteDireto> {
  final chave = const Uuid().v4();
  String periodo = 'day';
  bool busy = false;
  String? erro;
  Future<void> enviar() async {
    if (busy) return;
    setState(() {
      busy = true;
      erro = null;
    });
    try {
      final id = await widget.service.chamar('strider_create_direct_duel', {
        'p_target': widget.id,
        'p_period': periodo,
        'p_id': chave,
      });
      if (mounted) Navigator.pop(context, id as String);
    } catch (e) {
      if (mounted) setState(() => erro = ServicoSocial.erro(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Desafiar ${widget.nome}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const TextoStrider(
              'Duelo 1 × 1 • convite privado',
              style: TextStyle(color: StriderUI.emphasis),
            ),
            const SizedBox(height: 16),
            ResumoHistoricoDuelos(user: widget.id, service: widget.service),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in {
                  'day': 'Diário',
                  'weekend': 'Fim de semana',
                  'week': 'Semanal',
                  'month': 'Mensal',
                }.entries)
                  ChoiceChip(
                    label: Text(p.value),
                    selected: periodo == p.key,
                    onSelected: busy
                        ? null
                        : (_) => setState(() => periodo = p.key),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (erro != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AvisoDuelo(erro!),
              ),
            FilledButton.icon(
              onPressed: busy ? null : enviar,
              icon: const Icon(Icons.bolt),
              label: Text(busy ? 'ENVIANDO…' : 'ENVIAR CONVITE'),
            ),
          ],
        ),
      ),
    ),
  );
}
