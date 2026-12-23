import 'dart:math' as math;

import 'package:strider/modelos/modalidade_atividade.dart';

import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../mapa/mapa_corrida_mapbox.dart' show coordenadasRotaMapbox;
import '../mapa/trechos_percurso.dart';
import '../servico_armazenamento.dart';
import '../ui/atividade_deslizavel.dart';
import '../ui/card_corrida.dart';
import 'detalhes_corrida.dart';
import '../ui/resumo_estatisticas_corrida.dart';

List<Map<String, dynamic>> filtrarHistorico(
  List<Map<String, dynamic>> corridas,
  String periodo,
  DateTime agora, {
  bool incluirPedal = false,
  DateTimeRange? intervalo,
}) {
  final hoje = DateTime(agora.year, agora.month, agora.day);
  final inicio = switch (periodo) {
    'Diário' => hoje,
    'Semanal' => hoje.subtract(Duration(days: hoje.weekday - 1)),
    'Mensal' => DateTime(agora.year, agora.month),
    'Personalizado' =>
      intervalo == null ? null : DateUtils.dateOnly(intervalo.start),
    _ => null,
  };
  final fim = switch (periodo) {
    'Diário' => hoje.add(const Duration(days: 1)),
    'Semanal' =>
      hoje
          .subtract(Duration(days: hoje.weekday - 1))
          .add(const Duration(days: 7)),
    'Mensal' => DateTime(agora.year, agora.month + 1),
    'Personalizado' =>
      intervalo == null
          ? null
          : DateTime(
              intervalo.end.year,
              intervalo.end.month,
              intervalo.end.day + 1,
            ),
    _ => null,
  };
  return corridas.where((r) {
    if (!incluirPedal && !ModalidadeAtividade.doRegistro(r).pontuaCorrida) {
      return false;
    }
    final data = DateTime.tryParse(r['data'] ?? '')?.toLocal();
    return data != null &&
        (inicio == null || !data.isBefore(inicio)) &&
        (fim == null || data.isBefore(fim));
  }).toList();
}

String dataHistorico(String raw) {
  final d = DateTime.parse(raw).toLocal();
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

class HistoricoEstatisticas extends StatefulWidget {
  const HistoricoEstatisticas({
    super.key,
    this.minhasAtividades = false,
    this.dadosEmbutidos,
    this.onPublicar,
  });

  final bool minhasAtividades;
  final ({
    List<Map<String, dynamic>> corridas,
    Map<String, dynamic> perfil,
    Future<void> Function() atualizar,
  })?
  dadosEmbutidos;
  final ValueChanged<String>? onPublicar;

  @override
  State<HistoricoEstatisticas> createState() => _HistoricoEstatisticasState();
}

class _HistoricoEstatisticasState extends State<HistoricoEstatisticas> {
  List<Map<String, dynamic>>? corridas;
  Map<String, dynamic> perfil = const {};
  String periodo = 'Todo o histórico', busca = '';
  DateTimeRange? intervalo;
  String? erro;
  int _revisao = 0;
  late final conta = ServicoArmazenamento.contaAtual;
  @override
  void initState() {
    super.initState();
    if (widget.dadosEmbutidos == null) carregar();
  }

  Future<void> carregar() async {
    if (!mounted || conta != ServicoArmazenamento.contaAtual) return;
    final revisao = ++_revisao;
    try {
      final r = await ServicoArmazenamento.carregarCorridas();
      final autor = widget.minhasAtividades
          ? await ServicoArmazenamento.carregarDados()
          : const <String, dynamic>{};
      if (mounted &&
          revisao == _revisao &&
          conta == ServicoArmazenamento.contaAtual) {
        setState(() {
          corridas = r;
          perfil = autor;
          erro = null;
        });
      }
    } catch (_) {
      if (mounted && revisao == _revisao) {
        setState(() => erro = 'Não foi possível carregar o histórico.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final registros = conta == ServicoArmazenamento.contaAtual
        ? widget.dadosEmbutidos?.corridas ?? corridas
        : null;
    final lista =
        filtrarHistorico(
          registros ?? [],
          periodo,
          DateTime.now(),
          incluirPedal: widget.minhasAtividades,
          intervalo: intervalo,
        ).where((r) {
          if (busca.isEmpty) return true;
          final titulo = (r['atividade'] as Map?)?['title'] ?? 'Corrida';
          return '$titulo ${dataHistorico(r['data'])}'.toLowerCase().contains(
            busca,
          );
        }).toList();
    if (widget.minhasAtividades) {
      lista.sort(
        (a, b) =>
            DateTime.parse(b['data']).compareTo(DateTime.parse(a['data'])),
      );
    }
    final cabecalho = <Widget>[
      if (widget.minhasAtividades) ...[
        TextField(
          onChanged: (texto) =>
              setState(() => busca = texto.trim().toLowerCase()),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hint: TextoStrider('Pesquisar atividades'),
          ),
        ),
        const SizedBox(height: 16),
      ],
      if (!widget.minhasAtividades)
        FiltrosEstatisticasCorrida(
          periodo: periodo,
          intervalo: intervalo,
          aoSelecionar: (p) => setState(() => periodo = p),
          aoEscolherIntervalo: (r) => setState(() {
            intervalo = r;
            periodo = 'Personalizado';
          }),
        )
      else
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final p in ['Diário', 'Semanal', 'Mensal', 'Todo o histórico'])
              ChoiceChip(
                label: TextoStrider(p),
                selected: periodo == p,
                onSelected: (_) => setState(() => periodo = p),
              ),
          ],
        ),
      const SizedBox(height: 16),
      if (!widget.minhasAtividades && registros != null && erro == null) ...[
        ResumoEstatisticasCorrida(
          atividades: [
            for (final r in lista)
              {
                'km': r['distanciaKm'],
                'seconds': r['segundosTotais'],
                'kcal': (r['atividade'] as Map?)?['kcal'] ?? r['kcal'],
              },
          ],
        ),
        const SizedBox(height: 16),
      ],
      if (registros == null && erro == null) const LinearProgressIndicator(),
      if (erro != null)
        TextButton(onPressed: carregar, child: Text('$erro Tentar novamente')),
      if (registros != null && lista.isEmpty)
        TextoStrider(
          busca.isNotEmpty
              ? 'Nenhuma atividade encontrada.'
              : widget.minhasAtividades
              ? 'Nenhuma atividade neste período.'
              : 'Nenhuma corrida neste período.',
        ),
    ];
    final corpo = SliverPadding(
      padding: widget.dadosEmbutidos != null
          ? EdgeInsets.zero
          : const EdgeInsets.all(18),
      sliver: SliverList.builder(
        itemCount:
            cabecalho.length + (widget.minhasAtividades ? lista.length : 0),
        itemBuilder: (context, indice) {
          if (indice < cabecalho.length) return cabecalho[indice];
          final i = indice - cabecalho.length;
          final corrida = lista[i];
          return Column(
            key: ValueKey(corrida['id']),
            children: [
              if (i > 0) const Divider(height: 1, color: Colors.white12),
              _atividade(context, corrida),
            ],
          );
        },
      ),
    );
    if (widget.dadosEmbutidos != null) return corpo;
    return Scaffold(
      appBar: AppBar(
        title: TextoStrider(
          widget.minhasAtividades
              ? 'Minhas atividades'
              : 'Estatísticas e evolução',
        ),
      ),
      body: CustomScrollView(slivers: [corpo]),
    );
  }

  Widget _atividade(BuildContext context, Map<String, dynamic> corrida) {
    final perfilAtual = widget.dadosEmbutidos?.perfil ?? perfil;
    final atividade = corrida['atividade'] as Map? ?? const {};
    final id = corrida['id'] as String;
    final data = corrida['data'] as String;
    final modalidade = ModalidadeAtividade.doRegistro(corrida);
    final rota = coordenadasRotaMapbox(corrida['rota']);
    final passo = math.max(1, (rota.length / 200).ceil());
    final amostra = [
      for (final trecho in trechosPercurso(rota))
        for (var i = 0; i < trecho.length; i++)
          if (i % passo == 0 || i == trecho.length - 1) trecho[i],
    ];
    var minLat = double.infinity, minLng = double.infinity;
    var maxLat = double.negativeInfinity, maxLng = double.negativeInfinity;
    for (final ponto in amostra) {
      minLat = math.min(minLat, ponto.latitude);
      minLng = math.min(minLng, ponto.longitude);
      maxLat = math.max(maxLat, ponto.latitude);
      maxLng = math.max(maxLng, ponto.longitude);
    }

    void abrir([int pagina = 0]) {
      if (conta != ServicoArmazenamento.contaAtual) return;
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => DetalhesCorrida(
            corrida,
            paginaInicial: pagina,
            onPublicar: widget.onPublicar == null
                ? null
                : () => widget.onPublicar!(id),
          ),
        ),
      );
    }

    return AtividadeDeslizavel(
      corrida: corrida,
      onExcluir: widget.dadosEmbutidos?.atualizar ?? carregar,
      child: CardCorrida(
        post: {
          'name': perfilAtual['nome'] ?? mensagemStrider(context, 'Você'),
          'avatar': perfilAtual['avatar'] ?? '🏃',
          'frame': perfilAtual['molduraEquipada'],
          'prestige': perfilAtual['prestigio'],
          'caption':
              atividade['title'] ?? mensagemStrider(context, modalidade.nome),
          'post_type': 'activity',
          'km': corrida['distanciaKm'],
          'seconds': corrida['segundosTotais'],
          'activity_type': modalidade.id,
          'moving_seconds': atividade['moving_seconds'],
          'media': atividade['media'] ?? corrida['media'],
          'media_bucket': corrida['media_bucket'],
          'photo_path': corrida['photo_path'],
          'personal_records': corrida['personal_records'],
          'feed_map': [
            for (final p in amostra)
              {
                'lat': p.latitude,
                'lng': p.longitude,
                if (p is InicioTrecho) chaveInicioTrecho: 1,
              },
          ],
          'route': amostra.isEmpty
              ? corrida['route']
              : [
                  for (final p in amostra)
                    {
                      'x': maxLng == minLng
                          ? .5
                          : (p.longitude - minLng) / (maxLng - minLng),
                      'y': maxLat == minLat
                          ? .5
                          : (maxLat - p.latitude) / (maxLat - minLat),
                      if (p is InicioTrecho) chaveInicioTrecho: 1,
                    },
                ],
        },
        subtitulo: [
          dataHistorico(data),
          if (!modalidade.pontuaCorrida)
            mensagemStrider(context, modalidade.nome),
          if (corrida['_sync'] == 'pendente')
            mensagemStrider(
              context,
              'Salvo localmente • Aguardando sincronização',
            ),
        ].join(' · '),
        somenteLeitura: true,
        resumoNoFeed: true,
        onAbrir: abrir,
        onAbrirAnexo: abrir,
      ),
    );
  }
}
