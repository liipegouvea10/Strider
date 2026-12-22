import '../modelos/modalidade_atividade.dart';
import 'package:strider/l10n/texto_strider.dart';
import 'dart:io';
import 'dart:async';
import '../mapa/mapa_corrida_mapbox.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../ui/strider_ui.dart';
import '../ui/midias_atividade.dart';
import '../ui/card_corrida.dart';

class TelaSalvarAtividade extends StatefulWidget {
  const TelaSalvarAtividade({
    super.key,
    required this.rota,
    required this.km,
    required this.segundos,
    required this.salvar,
    this.descartar,
    this.modalidade = ModalidadeAtividade.corrida,
    this.segundosMovimento = 0,
  });
  final List<Map<String, double>> rota;
  final double km;
  final int segundos, segundosMovimento;
  final ModalidadeAtividade modalidade;
  final Future<void> Function(Map<String, dynamic>) salvar;
  final Future<void> Function()? descartar;
  @override
  State<TelaSalvarAtividade> createState() => _TelaSalvarAtividadeState();
}

class _TelaSalvarAtividadeState extends State<TelaSalvarAtividade> {
  late final titulo = TextEditingController(
    text: switch (widget.modalidade) {
      ModalidadeAtividade.corrida => 'Minha conquista de hoje',
      ModalidadeAtividade.caminhada => 'Minha caminhada',
      ModalidadeAtividade.ciclismo => 'Minha pedalada',
    },
  );
  String visibilidade = 'public';
  bool busy = false;
  String? erro;
  bool committed = false;
  Future<void> apagar(String path) async {
    try {
      await File(path).delete();
    } catch (_) {}
  }

  final midias = <Map<String, String>>[];
  @override
  void dispose() {
    if (!committed) {
      for (final m in midias) {
        unawaited(apagar(m['path']!));
      }
    }
    titulo.dispose();
    super.dispose();
  }

  Future<void> midia(bool video) async {
    if (midias.length >= 4) {
      setState(() => erro = 'Adicione até quatro anexos.');
      return;
    }
    setState(() => busy = true);
    try {
      final picker = ImagePicker();
      final file = video
          ? await picker.pickVideo(
              source: ImageSource.gallery,
              maxDuration: const Duration(minutes: 2),
            )
          : await picker.pickImage(
              requestFullMetadata: false,
              source: ImageSource.gallery,
              imageQuality: 85,
            );
      if (file != null) {
        final folder = await getApplicationDocumentsDirectory();
        if (await file.length() > 50 * 1024 * 1024) {
          throw StateError('Arquivo maior que 50 MB.');
        }
        final ext = file.path
            .split('.')
            .last
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]'), '');
        final path =
            '${folder.path}/atividade_${DateTime.now().microsecondsSinceEpoch}.$ext';
        await File(file.path).copy(path);
        if (!mounted) {
          await apagar(path);
          return;
        }
        if (mounted) {
          setState(
            () => midias.add({'path': path, 'kind': video ? 'video' : 'photo'}),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => erro =
              'Não foi possível adicionar a mídia. Verifique a permissão da galeria.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> confirmar() async {
    if (busy) return;
    if (titulo.text.trim().isEmpty) {
      setState(() => erro = 'Dê um título à sua conquista.');
      return;
    }
    setState(() {
      busy = true;
      erro = null;
    });
    try {
      // The callback closes this route only after the local transaction commits.
      committed = true;
      await widget.salvar({
        'title': titulo.text.trim(),
        'description': '',
        'private_notes': '',
        'activity_type': widget.modalidade.id,
        'tag': 'Treino leve',
        'effort': 'Moderado',
        'visibility': visibilidade,
        'muted': visibilidade == 'private',
        if (visibilidade != 'private' &&
            coordenadasRotaMapbox(widget.rota).length >= 4)
          'share_map': true,
        'media': midias,
      });
    } catch (e) {
      committed = false;
      if (mounted) {
        setState(
          () => erro =
              'Não foi possível salvar. Seus dados continuam nesta tela para tentar novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> descartar() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final confirmado = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const TextoStrider('Descartar atividade?'),
          content: const TextoStrider(
            'Esta atividade não será salva. O percurso e os anexos serão descartados.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const TextoStrider('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const TextoStrider('Descartar'),
            ),
          ],
        ),
      );
      if (confirmado != true || !mounted) return;
      if (widget.descartar != null) {
        await widget.descartar!();
      } else {
        Navigator.pop(context, true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => erro = 'Não foi possível descartar. Tente novamente.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget metrica(String valor, String legenda) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(valor, style: StriderUI.metricaCorrida.copyWith(fontSize: 20)),
      Text(
        legenda,
        style: TextStyle(
          fontSize: 11,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final rota = coordenadasRotaMapbox(widget.rota);
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: const TextoStrider('Salvar atividade'),
          leading: IconButton(
            tooltip: mensagemStrider(context, 'Voltar para a corrida'),
            onPressed: busy ? null : () => Navigator.pop(context, false),
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              12 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy ? null : confirmar,
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        if (!busy)
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            color: Color(0xFF087739),
                            size: 20,
                          ),
                        TextoStrider(busy ? 'Aguarde…' : 'Salvar Atividade'),
                      ],
                    ),
                  ),
                ),
                TextButton(
                  onPressed: busy ? null : descartar,
                  child: TextoStrider(
                    'Descartar Atividade',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          children: [
            TextField(
              controller: titulo,
              maxLength: 100,
              enabled: !busy,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Título da atividade',
                counterText: '',
              ),
            ),
            const SizedBox(height: 20),
            PremiumCard(
              padding: const EdgeInsets.all(16),
              child: LayoutBuilder(
                builder: (ctx, box) {
                  final compacto =
                      box.maxWidth >= 270 &&
                      MediaQuery.textScalerOf(ctx).scale(12) <= 18;
                  final itens = [
                    metrica('${widget.km.toStringAsFixed(2)} km', 'DISTÂNCIA'),
                    metrica(
                      widget.modalidade.ritmoOuVelocidade(
                        widget.km,
                        widget.segundosMovimento > 0
                            ? widget.segundosMovimento
                            : widget.segundos,
                      ),
                      widget.modalidade.pontuaCorrida
                          ? 'PACE MÉDIO'
                          : widget.modalidade.tituloFrequencia,
                    ),
                    metrica(tempoFeed(widget.segundos), 'TEMPO TOTAL'),
                  ];
                  return compacto
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: itens
                              .map((e) => Expanded(child: e))
                              .toList(),
                        )
                      : Wrap(spacing: 24, runSpacing: 16, children: itens);
                },
              ),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 160,
                child: rota.isNotEmpty
                    ? MapaCorridaMapbox(
                        preview: true,
                        posicao: rota.last,
                        rota: rota,
                      )
                    : const Center(
                        child: TextoStrider('Percurso indisponível'),
                      ),
              ),
            ),
            if (visibilidade != 'private' && rota.length >= 4)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: TextoStrider(
                  'O mapa será compartilhado com início e fim do percurso ocultos.',
                  style: TextStyle(color: StriderUI.secondary, fontSize: 12),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: busy ? null : () => midia(false),
                  icon: const Icon(
                    Icons.add_a_photo_outlined,
                    size: 20,
                    color: StriderUI.activeText,
                  ),
                  label: const TextoStrider('Foto'),
                ),
                TextButton.icon(
                  onPressed: busy ? null : () => midia(true),
                  icon: const Icon(
                    Icons.video_library_outlined,
                    size: 20,
                    color: StriderUI.activeText,
                  ),
                  label: const TextoStrider('Vídeo'),
                ),
                PopupMenuButton<String>(
                  enabled: !busy,
                  tooltip: 'Visibilidade da atividade',
                  initialValue: visibilidade,
                  onSelected: (v) => setState(() => visibilidade = v),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'private',
                      child: TextoStrider('Somente eu'),
                    ),
                    PopupMenuItem(
                      value: 'public',
                      child: TextoStrider('Para todos (Feed)'),
                    ),
                    PopupMenuItem(
                      value: 'clan',
                      child: TextoStrider('Compartilhar com clãs'),
                    ),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          visibilidade == 'private'
                              ? Icons.lock_outline
                              : Icons.people_outline,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            {
                              'private': 'Somente eu',
                              'public': 'Para todos (Feed)',
                              'clan': 'Clãs',
                            }[visibilidade]!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(Icons.expand_more, size: 16),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (midias.isNotEmpty)
              SizedBox(
                height: 84,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: midias.length,
                  separatorBuilder: (_, i) => const SizedBox(width: 8),
                  itemBuilder: (ctx, i) {
                    final m = midias[i];
                    return SizedBox(
                      width: 84,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: InkWell(
                              onTap: busy
                                  ? null
                                  : () => showModalBottomSheet<void>(
                                      context: context,
                                      isScrollControlled: true,
                                      showDragHandle: true,
                                      builder: (_) => SafeArea(
                                        child: SingleChildScrollView(
                                          padding: const EdgeInsets.all(16),
                                          child: MidiasAtividade(media: [m]),
                                        ),
                                      ),
                                    ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: m['kind'] == 'photo'
                                    ? Image.file(
                                        File(m['path']!),
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, e, s) =>
                                            const Icon(Icons.image_outlined),
                                      )
                                    : const Center(
                                        child: Icon(Icons.play_circle_outline),
                                      ),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.topRight,
                            child: IconButton(
                              tooltip: 'Remover anexo ${i + 1}',
                              onPressed: busy
                                  ? null
                                  : () {
                                      setState(() => midias.remove(m));
                                      unawaited(apagar(m['path']!));
                                    },
                              icon: const Icon(Icons.cancel, size: 20),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            if (erro != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  erro!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
