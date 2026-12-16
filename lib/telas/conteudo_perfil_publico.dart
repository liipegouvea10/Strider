import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../servico_feed.dart';
import '../modelos/progressao_corrida.dart';
import '../ui/strider_ui.dart';
import '../ui/card_corrida.dart';
import '../ui/midias_atividade.dart';
import 'tela_conquistas.dart';
import 'hierarquia_patentes.dart';
import 'estatisticas_corredor.dart';
import '../ui/feedback_strider.dart';

class ProgressoPublico extends StatefulWidget {
  const ProgressoPublico({
    super.key,
    required this.id,
    required this.service,
    this.trofeus = false,
    this.nome,
  });
  final String id;
  final ServicoFeed service;
  final bool trofeus;
  final String? nome;
  @override
  State<ProgressoPublico> createState() => _ProgressoPublicoState();
}

class _ProgressoPublicoState extends State<ProgressoPublico> {
  Map<String, dynamic>? dados;
  String? erro;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final d = await widget.service.pagina(
        widget.trofeus
            ? 'strider_public_trophies'
            : 'strider_public_profile_details',
        {'p_user': widget.id},
      );
      if (mounted) {
        setState(() {
          dados = d;
          erro = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => erro = 'Não foi possível carregar os dados públicos.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = dados;
    if (erro != null) {
      return TextButton(onPressed: load, child: Text('$erro Tentar novamente'));
    }
    if (d == null) return const LinearProgressIndicator();
    if (widget.trofeus) {
      return TelaConquistas(
        embedded: true,
        visitante: true,
        catalogoCompleto: true,
        somenteLeitura: true,
        localItems: List<Map<String, dynamic>>.from(d['items'] as List? ?? []),
      );
    }
    final p = ProgressaoCorrida(
      kmCarreira: (d['km_total'] as num? ?? 0).toDouble(),
      kmBase: (d['prestige_base_km'] as num? ?? 0).toDouble(),
      prestigio: (d['prestige'] as num? ?? 0).toInt(),
    );
    return ToqueStrider(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => EstatisticasCorredor(
            id: widget.id,
            service: widget.service,
            nome: widget.nome,
          ),
        ),
      ),
      child: PremiumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextoStrider(
              'SUA PATENTE',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            Text(
              p.patente.toUpperCase(),
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(color: StriderUI.primary),
            ),
            const SizedBox(height: 12),
            ProgressoRelevo(value: p.progresso, label: p.textoProgresso),
            const SizedBox(height: 8),
            Text(p.textoProgresso),
            const SizedBox(height: 20),
            Wrap(
              spacing: 24,
              runSpacing: 16,
              children: [
                Metrica(
                  (d['km_total'] as num? ?? 0).toStringAsFixed(1),
                  'km total',
                ),
                Metrica('${d['runs'] ?? 0}', 'Corridas'),
                Metrica(
                  tempoFeed(d['seconds'] as num? ?? 0),
                  'Tempo acumulado',
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(color: Colors.white24),
            AcessoGaleriaProgressao(progressao: p, nome: widget.nome),
            const SizedBox(height: 12),
            const Row(
              children: [
                Expanded(child: TextoStrider('Ver estatísticas do corredor')),
                Icon(Icons.chevron_right, size: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class GaleriaPublica extends StatefulWidget {
  const GaleriaPublica({super.key, required this.id, required this.service});
  final String id;
  final ServicoFeed service;
  @override
  State<GaleriaPublica> createState() => _GaleriaPublicaState();
}

class _GaleriaPublicaState extends State<GaleriaPublica> {
  final items = <Map<String, dynamic>>[];
  int total = 0;
  bool busy = false;
  String? erro;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final d = await widget.service.pagina('strider_public_gallery', {
        'p_user': widget.id,
        'p_offset': items.length,
      });
      if (mounted) {
        setState(() {
          items.addAll(itensFeed(d));
          total = (d['count'] as num? ?? 0).toInt();
          erro = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => erro = 'Não foi possível carregar as fotos.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ProgressoPublico(id: widget.id, service: widget.service, trofeus: true),
      const SizedBox(height: 20),
      TextoStrider(
        'Fotos de atividades públicas',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      if (!busy && erro == null && items.isEmpty)
        const TextoStrider('Nenhuma foto pública por enquanto.'),
      for (final p in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: PremiumCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p['caption'] ?? ''),
                const SizedBox(height: 8),
                if (p['photo_path'] is String) FotoFeed(path: p['photo_path']),
                MidiasAtividade(media: p['media'] as List? ?? []),
              ],
            ),
          ),
        ),
      if (busy) const LinearProgressIndicator(),
      if (erro != null || items.length < total)
        TextButton(
          onPressed: busy ? null : load,
          child: Text(erro ?? 'Carregar mais fotos'),
        ),
    ],
  );
}
