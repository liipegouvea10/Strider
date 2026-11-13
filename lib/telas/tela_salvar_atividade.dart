import 'dart:io';
import 'dart:async';
import 'package:latlong2/latlong.dart';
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
  });
  final List<Map<String, double>> rota;
  final double km;
  final int segundos;
  final Future<void> Function(Map<String, dynamic>) salvar;
  @override
  State<TelaSalvarAtividade> createState() => _TelaSalvarAtividadeState();
}

class _TelaSalvarAtividadeState extends State<TelaSalvarAtividade> {
  final titulo = TextEditingController(text: 'Minha conquista de hoje');
  final descricao = TextEditingController(), notas = TextEditingController();
  String tipo = 'run',
      tag = 'Treino leve',
      esforco = 'Moderado',
      visibilidade = 'private';
  bool silencio = true, busy = false;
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
    descricao.dispose();
    notas.dispose();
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
        'description': descricao.text.trim(),
        'private_notes': notas.text.trim(),
        'activity_type': tipo,
        'tag': tag,
        'effort': esforco,
        'visibility': silencio ? 'private' : visibilidade,
        'muted': silencio,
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

  Widget escolhas(
    String title,
    List<String> values,
    String selected,
    void Function(String) change,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: values
            .map(
              (v) => ChoiceChip(
                label: Text(v),
                selected: v == selected,
                onSelected: busy ? null : (_) => setState(() => change(v)),
              ),
            )
            .toList(),
      ),
      const SizedBox(height: 22),
    ],
  );
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 100,
        leading: TextButton(
          onPressed: busy ? null : () => Navigator.pop(context, false),
          child: const Text('Retomar'),
        ),
        title: const Text('Sua conquista', style: TextStyle(fontSize: 15)),
        actions: [
          TextButton(
            onPressed: busy ? null : confirmar,
            child: Text(busy ? 'Salvando…' : 'Salvar Atividade'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'CADA PASSO.\nUMA NOVA HISTÓRIA.',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 20),
          PremiumCard(
            child: Text(
              '${widget.km.toStringAsFixed(2)} km  •  ${tempoFeed(widget.segundos)}',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: titulo,
            maxLength: 100,
            enabled: !busy,
            decoration: const InputDecoration(labelText: 'Título da atividade'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: descricao,
            maxLength: 1000,
            maxLines: 3,
            enabled: !busy,
            decoration: const InputDecoration(
              labelText: 'Descrição / comentários',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: notas,
            maxLength: 2000,
            maxLines: 3,
            enabled: !busy,
            decoration: const InputDecoration(
              labelText: 'Notas privadas',
              helperText:
                  'Visíveis somente para você. Nunca publicadas no feed.',
            ),
          ),
          const SizedBox(height: 22),
          DropdownButtonFormField<String>(
            initialValue: tipo,
            decoration: const InputDecoration(labelText: 'Atividade'),
            items: const [
              DropdownMenuItem(value: 'run', child: Text('Corrida')),
              DropdownMenuItem(value: 'walk', child: Text('Caminhada')),
              DropdownMenuItem(value: 'cycle', child: Text('Ciclismo')),
            ],
            onChanged: busy ? null : (v) => setState(() => tipo = v!),
          ),
          if (tipo == 'cycle')
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Ciclismo não concede Honra, XP, ranking ou pontuação de duelos.',
                style: TextStyle(color: Colors.amber),
              ),
            ),
          const SizedBox(height: 20),
          if (widget.rota.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 240,
                child: MapaCorridaMapbox(
                  preview: true,
                  posicao: LatLng(
                    widget.rota.last['lat']!,
                    widget.rota.last['lng']!,
                  ),
                  rota: widget.rota
                      .map((p) => LatLng(p['lat']!, p['lng']!))
                      .toList(),
                ),
              ),
            )
          else
            const PremiumCard(child: Text('Trajeto GPS indisponível.')),
          const SizedBox(height: 12),
          const Text(
            'Até 4 anexos, com até 50 MB cada. O envio será retomado quando houver conexão.',
            style: TextStyle(fontSize: 12, color: Colors.white54),
          ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: busy ? null : () => midia(false),
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text('Adicionar fotos'),
              ),
              OutlinedButton.icon(
                onPressed: busy ? null : () => midia(true),
                icon: const Icon(Icons.video_library_outlined),
                label: const Text('Adicionar vídeo'),
              ),
            ],
          ),
          for (final m in midias)
            ListTile(
              leading: Icon(
                m['kind'] == 'video' ? Icons.videocam : Icons.image,
              ),
              title: Text(
                m['kind'] == 'video' ? 'Vídeo adicionado' : 'Foto adicionada',
              ),
              subtitle: const Text(
                'Compartilhado somente conforme a visibilidade da atividade',
              ),
              trailing: IconButton(
                onPressed: busy
                    ? null
                    : () {
                        setState(() => midias.remove(m));
                        unawaited(apagar(m['path']!));
                      },
                icon: const Icon(Icons.close),
              ),
            ),
          if (midias.isNotEmpty) MidiasAtividade(media: midias),
          const SizedBox(height: 22),
          escolhas(
            'Tag da atividade',
            ['Treino leve', 'Longão', 'Intervalado', 'Corrida de Clã'],
            tag,
            (v) => tag = v,
          ),
          escolhas(
            'Grau de esforço',
            ['Fácil', 'Moderado', 'Difícil', 'Épico'],
            esforco,
            (v) => esforco = v,
          ),
          DropdownButtonFormField<String>(
            initialValue: visibilidade,
            decoration: const InputDecoration(labelText: 'Visibilidade'),
            items: const [
              DropdownMenuItem(value: 'public', child: Text('Todos')),
              DropdownMenuItem(value: 'clan', child: Text('Clãs')),
              DropdownMenuItem(value: 'private', child: Text('Somente Eu')),
            ],
            onChanged: busy ? null : (v) => setState(() => visibilidade = v!),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: silencio,
            onChanged: busy ? null : (v) => setState(() => silencio = v!),
            title: const Text(
              'Não publicar no feed Início nem nos feeds de clubes',
            ),
            subtitle: const Text(
              'A atividade permanece privada no seu perfil.',
            ),
          ),
          if (erro != null)
            Text(erro!, style: const TextStyle(color: Colors.redAccent)),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy ? null : confirmar,
            child: Text(busy ? 'Salvando…' : 'Salvar Atividade'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    ),
  );
}
