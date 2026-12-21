import 'package:strider/modelos/modalidade_atividade.dart';

import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../servico_assinatura.dart';
import '../servico_armazenamento.dart';
import '../social/tela_notificacoes.dart';
import '../telas/detalhes_corrida.dart';
import '../telas/tela_planos.dart';
import '../telas/telas_social.dart' show paceTexto;
import '../ui/strider_ui.dart';
import '../ui/cores_strider.dart';
import '../voz/controle_voz.dart';
import 'agenda_planilha.dart';
import 'ajuste_planilha.dart';
import 'evolucao_planilha.dart';
import 'tipos_treino_planilha.dart';
import 'componentes_planilha.dart';
import 'modelo_planilha.dart';
import 'servico_planilhas.dart';

String _duracaoSessao(int segundos) {
  final horas = segundos ~/ 3600;
  final minutos = segundos ~/ 60 % 60;
  final resto = segundos % 60;
  return [
    if (horas > 0) '${horas}h',
    if (minutos > 0) '$minutos min',
    if (resto > 0 || segundos == 0) '${resto}s',
  ].join(' ');
}

String metaSessao(int segundos, double km) => [
  if (segundos > 0 || km == 0) _duracaoSessao(segundos),
  if (km > 0) kmPlanilha(km),
].join(' + ');

typedef IniciarTreinoPlanejado =
    Future<void> Function(
      TreinoPlanilha treino,
      Future<void> Function(Map<String, dynamic> resultado) salvar,
    );

class TelaPlanilhas extends StatefulWidget {
  const TelaPlanilhas({
    super.key,
    required this.conta,
    required this.iniciar,
    this.sessao,
    this.abrirAgendaAoEntrar = false,
    this.servico,
  });
  final String conta;
  final String? sessao;
  final bool abrirAgendaAoEntrar;
  final ServicoPlanilhas? servico;
  final IniciarTreinoPlanejado iniciar;
  @override
  State<TelaPlanilhas> createState() => _TelaPlanilhasState();
}

class _TelaPlanilhasState extends State<TelaPlanilhas> {
  late final _servico = widget.servico ?? ServicoPlanilhas(widget.conta);
  List<PlanoTreino> _planos = [];
  PlanoTreino? _selecionado;
  bool _acesso = false,
      _carregando = true,
      _ocupado = false,
      _abriuAviso = false;
  bool _consultaFalhou = false;
  int _semana = 1;
  String _filtro = 'Todos';
  bool _salvandoAvisos = false;
  String? _preco;
  PlanoTreino? get _ativo => _planos.where((p) => !p.encerrado).firstOrNull;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final acesso = await _servico.verificarAcesso();
      if (acesso == null) {
        if (mounted) setState(() => _consultaFalhou = true);
        return;
      }
      final planos = acesso ? await _servico.listar() : <PlanoTreino>[];
      if (!mounted) return;
      setState(() {
        final idAnterior = _selecionado?.id;
        _consultaFalhou = false;
        _acesso = acesso;
        _planos = planos;
        final anterior = planos.where((p) => p.id == idAnterior).firstOrNull;
        _selecionado = anterior ?? _ativo;
        if (anterior == null) {
          _semana = _ativo?.proximo(DateTime.now())?.semana ?? 1;
          _filtro = 'Todos';
        } else {
          _semana = _semana.clamp(1, anterior.objetivo.semanas);
        }
      });
      if (_ativo case final plano?
          when widget.abrirAgendaAoEntrar && !_abriuAviso) {
        _abriuAviso = true;
        final agora = DateTime.now();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _abrirAgenda(plano, plano.proximo(agora)?.data ?? agora);
        });
      }
      if (acesso && !_abriuAviso && widget.sessao != null) {
        _abriuAviso = true;
        for (final plano in planos) {
          final treino = plano.treinos
              .where((t) => t.id == widget.sessao)
              .firstOrNull;
          if (treino != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _abrirTreino(plano, treino);
            });
            break;
          }
        }
        if (!planos.any((p) => p.treinos.any((t) => t.id == widget.sessao))) {
          _aviso('Este treino já não está disponível na sua planilha.');
        }
      }
      if (!acesso) {
        final preco = await GatewayRevenueCat.instance.precoPlanilhas();
        if (mounted) setState(() => _preco = preco);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _consultaFalhou = true);
      }
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  void _aviso(String texto) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: TextoStrider(texto)));

  Future<void> _compra({bool restaurar = false}) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final gateway = GatewayRevenueCat.instance;
      if (restaurar) {
        await gateway.restaurar();
      } else {
        final resultado = await gateway.comprarPlanilhas();
        if (resultado == ResultadoCompra.cancelada) return;
        if (resultado == ResultadoCompra.pendente) {
          if (mounted) {
            _aviso(
              'Compra pendente. O acesso será liberado após a confirmação.',
            );
          }
          return;
        }
      }
      await gateway.atualizar();
      if (mounted) await _carregar();
      if (mounted && !_acesso) {
        _aviso(
          'Aguardando confirmação da loja. Atualize o acesso em instantes.',
        );
      }
    } catch (_) {
      if (mounted) {
        _aviso(
          'Não foi possível confirmar a compra. Tente restaurar ou atualizar o acesso.',
        );
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _salvar(PlanoTreino plano) async {
    try {
      final remoto = await _servico.salvar(plano);
      if (!mounted) return;
      setState(() {});
      if (!remoto) {
        _aviso(
          'Salvo neste aparelho. Os lembretes serão atualizados ao sincronizar.',
        );
      }
    } catch (_) {
      if (mounted) {
        _aviso('Não foi possível salvar a planilha neste aparelho.');
      }
    }
  }

  Future<void> _configurar() async {
    final lista = await ServicoArmazenamento.carregarCorridas();
    if (!mounted) return;
    final agora = DateTime.now();
    final recentes = lista.where((r) {
      final quando = DateTime.tryParse(r['data'] as String? ?? '');
      return ModalidadeAtividade.doRegistro(r).pontuaCorrida &&
          quando != null &&
          quando.isAfter(agora.subtract(const Duration(days: 28)));
    });
    final kmSemana =
        recentes.fold(
          0.0,
          (n, r) => n + (r['distanciaKm'] as num? ?? 0).toDouble(),
        ) /
        4;
    final novo = await Navigator.push<PlanoTreino>(
      context,
      MaterialPageRoute(
        builder: (_) => _ConfigurarPlanilha(kmSemana: kmSemana),
      ),
    );
    if (novo == null || !mounted || _ativo != null) return;
    setState(() {
      _planos.insert(0, novo);
      _selecionado = novo;
      _semana = novo.proximo(DateTime.now())?.semana ?? 1;
      _filtro = 'Todos';
    });
    await _salvar(novo);
  }

  Future<void> _sugerirAjuste(
    BuildContext rota,
    PlanoTreino plano, {
    TreinoPlanilha? origem,
    bool retomada = false,
  }) async {
    final propostas = proporAjustes(
      plano,
      DateTime.now(),
      origem: origem,
      retomada: retomada,
    );
    if (propostas.isEmpty) return;
    final confirma = await showDialog<bool>(
      context: rota,
      builder: (dialogo) => AlertDialog(
        title: Text(
          retomada ? 'Revisar minha semana' : 'Ajustar o próximo treino?',
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                retomada
                    ? 'Você teve treinos não realizados nos últimos dias. Veja uma opção de retomada para os próximos treinos.'
                    : 'Pelo esforço que você registrou, sugerimos um bloco principal mais leve.',
              ),
              const SizedBox(height: 12),
              for (final ajuste in propostas)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dataPlanilha(ajuste.treino.data, context),
                        style: Theme.of(dialogo).textTheme.titleMedium,
                      ),
                      Text(
                        'Antes · ${ajuste.treino.tipo} · ${metaSessao(ajuste.treino.segundosPrevistos, ajuste.treino.kmPrevistos)}',
                      ),
                      Text(
                        'Depois · ${AjustePlanilha.nome} · ${metaSessao(ajuste.segundos, ajuste.km)}',
                      ),
                    ],
                  ),
                ),
              const TextoStrider(
                'As datas e os dias de descanso ficam iguais.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo, false),
            child: const TextoStrider('Manter plano'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogo, true),
            child: const TextoStrider('Aplicar ajuste'),
          ),
        ],
      ),
    );
    if (!mounted || confirma != true) return;
    final agora = DateTime.now();
    if (!propostas.every((ajuste) => ajuste.podeAplicar(plano, agora))) {
      _aviso('A agenda mudou. Abra a sugestão novamente.');
      return;
    }
    for (final ajuste in propostas) {
      ajuste.aplicar();
    }
    setState(() {});
    await _salvar(plano);
  }

  Future<bool> _reagendar(
    BuildContext rota,
    PlanoTreino plano,
    TreinoPlanilha treino,
  ) async {
    final hoje = DateTime.now();
    final segunda = inicioSemanaPlanilha(treino.data);
    final domingo = DateTime(segunda.year, segunda.month, segunda.day + 6);
    if (domingo.isBefore(diaPlanilha(hoje))) {
      _aviso(
        'A semana deste treino já passou. Você pode seguir a partir do próximo.',
      );
      return false;
    }
    final primeiroDia = segunda.isAfter(hoje) ? segunda : diaPlanilha(hoje);
    final atual = diaPlanilha(treino.data);
    final dia = await escolherDataPlanilha(
      rota,
      initialDate: atual.isBefore(primeiroDia) ? primeiroDia : atual,
      firstDate: primeiroDia,
      lastDate: domingo,
    );
    if (dia == null || !mounted || !rota.mounted) return false;
    if (!plano.podeReagendar(treino, dia)) {
      _aviso('Escolha um dia livre na mesma semana que preserve os descansos.');
      return false;
    }
    final hora = await escolherHoraPlanilha(
      rota,
      TimeOfDay.fromDateTime(treino.data),
    );
    if (hora == null || !mounted || !rota.mounted) return false;
    final novaData = DateTime(
      dia.year,
      dia.month,
      dia.day,
      hora.hour,
      hora.minute,
    );
    if (!novaData.isAfter(DateTime.now())) {
      _aviso('Escolha um horário que ainda não passou.');
      return false;
    }
    if (!plano.podeReagendar(treino, dia)) return false;
    treino.data = novaData;
    await _salvar(plano);
    return true;
  }

  Future<void> _abrirAgenda(PlanoTreino plano, DateTime dia) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => TelaAgendaPlanilha(
            plano: plano,
            dataInicial: dia,
            abrir: (t) => _abrirTreino(plano, t),
            reagendar: (rota, t) => _reagendar(rota, plano, t),
          ),
        ),
      );

  Future<void> _abrirProgresso(PlanoTreino plano, DateTime dia) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => TelaEvolucaoPlanilha(
            plano: plano,
            dataInicial: dia,
            abrir: (treino) => _abrirTreino(plano, treino),
          ),
        ),
      );

  Future<void> _filtrarTreinos(PlanoTreino plano) async {
    final filtro = await showModalBottomSheet<({int semana, String estado})>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _FiltroTreinos(
        semanas: plano.objetivo.semanas,
        semanaInicial: _semana,
        estadoInicial: _filtro,
      ),
    );
    if (!mounted || filtro == null || _selecionado?.id != plano.id) return;
    setState(() {
      _semana = filtro.semana;
      _filtro = filtro.estado;
    });
  }

  Future<void> _abrirHistorico() async {
    final encerradas = _planos.where((plano) => plano.encerrado);
    final id = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => _PainelPlanilha(
        titulo: 'Histórico de planilhas',
        icone: Icons.folder_outlined,
        children: [
          if (encerradas.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: TextoStrider('Nenhuma planilha encerrada.'),
            )
          else
            for (final plano in encerradas)
              _AcaoPlanilha(
                icone: Icons.event_note_outlined,
                rotulo: plano.objetivo.nome,
                subtitulo: Text(
                  mensagemStrider(
                    sheet,
                    '{done} de {total} sessões concluídas',
                    {
                      'done': plano.treinos.where((t) => t.concluido).length,
                      'total': plano.treinos.length,
                    },
                  ),
                ),
                onTap: () => Navigator.pop(sheet, plano.id),
              ),
        ],
      ),
    );
    if (!mounted || id == null) return;
    final plano = _planos.where((p) => p.id == id).firstOrNull;
    if (plano != null) {
      setState(() {
        _selecionado = plano;
        _semana = 1;
        _filtro = 'Todos';
      });
    }
  }

  Future<void> _abrirAvisos(PlanoTreino plano) async {
    if (_salvandoAvisos) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AvisosPlanilha(
        lembretesIniciais: plano.lembretes,
        salvar: (valor) async {
          setState(() => _salvandoAvisos = true);
          try {
            final copia = PlanoTreino.fromMap({
              ...plano.toMap(),
              'reminders': valor,
            });
            final sincronizou = await _servico.salvar(copia);
            if (mounted) {
              plano.lembretes = valor;
              for (final registro in _planos.where((p) => p.id == plano.id)) {
                registro.lembretes = valor;
              }
            }
            return sincronizou;
          } finally {
            if (mounted) setState(() => _salvandoAvisos = false);
          }
        },
      ),
    );
  }

  Future<void> _abrirTreino(PlanoTreino plano, TreinoPlanilha treino) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (rota) => _FichaTreino(
          treino: treino,
          podeIniciar: !plano.encerrado,
          podeAjustar: () =>
              proporAjustes(plano, DateTime.now(), origem: treino).isNotEmpty,
          ajustar: () => _sugerirAjuste(rota, plano, origem: treino),
          reagendar: plano.encerrado
              ? null
              : () => _reagendar(rota, plano, treino),
          podeMoverProximo: () =>
              !plano.encerrado && plano.proximo(DateTime.now()) != null,
          reagendarProximo: () async {
            final proximo = plano.proximo(DateTime.now());
            if (proximo != null && proximo != treino) {
              await _reagendar(rota, plano, proximo);
            }
          },
          pular: plano.encerrado
              ? null
              : () async {
                  treino.pulado = true;
                  await _salvar(plano);
                },
          iniciar: plano.encerrado
              ? null
              : () => widget.iniciar(treino, (resultado) async {
                  final id = resultado['idCorrida'];
                  if (id is! String ||
                      treino.iniciado ||
                      plano.treinos.any((t) => t.atividadeId == id)) {
                    return;
                  }
                  treino.atividadeId = id;
                  treino.segundos = resultado['training_seconds'] as int?;
                  treino.km = (resultado['km'] as num?)?.toDouble();
                  treino.concluidas = resultado['training_steps'] as int? ?? 0;
                  await _salvar(plano);
                }),
          avaliar: (esforco, motivo) async {
            await _salvarAvaliacao(plano, treino, esforco, motivo);
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _salvarAvaliacao(
    PlanoTreino plano,
    TreinoPlanilha treino,
    String? esforco,
    MotivoTreino? motivo,
  ) async {
    treino.esforco = esforco;
    treino.motivo = motivo?.name;
    await _salvar(plano);
  }

  @override
  Widget build(BuildContext context) {
    final plano = _selecionado;
    final treinos = plano?.treinos.where((t) => t.semana == _semana).toList()
      ?..sort((a, b) => a.data.compareTo(b.data));
    final agora = DateTime.now();
    final proximo = plano?.proximo(agora);
    final primeiraSessao = plano?.treinos.firstOrNull;
    final inicio = primeiraSessao == null
        ? null
        : DateTime(
            primeiraSessao.data.year,
            primeiraSessao.data.month,
            primeiraSessao.data.day + (_semana - primeiraSessao.semana) * 7,
          );
    return Scaffold(
      appBar: AppBar(
        title: TextoStrider(
          _acesso && plano != null ? 'Minha planilha' : 'Planilhas Strider',
        ),
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _consultaFalhou
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const TextoStrider('Acesso à planilha indisponível'),
                    TextButton(
                      onPressed: () {
                        setState(() => _carregando = true);
                        _carregar();
                      },
                      child: const TextoStrider('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _carregar,
              child: ListView(
                key: ValueKey(plano?.id),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(18),
                children: [
                  if (!_acesso) ...[
                    _AcessoPlanilha(
                      preco: _preco,
                      comprar: _ocupado || _preco == null
                          ? null
                          : () => _compra(),
                      verPro: _ocupado
                          ? null
                          : () async {
                              await Navigator.push<void>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const TelaPlanos(),
                                ),
                              );
                              if (mounted) await _carregar();
                            },
                      mostrarRestaurar: widget.conta != 'visitante',
                      restaurar: _ocupado
                          ? null
                          : () => _compra(restaurar: true),
                    ),
                  ] else if (plano == null) ...[
                    PremiumCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextoStrider(
                            'Acesso liberado',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          const TextoStrider(
                            'Escolha um objetivo e organize os treinos de acordo com a sua semana.',
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _configurar,
                            child: const TextoStrider('Montar minha planilha'),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    TextoStrider(
                      plano.objetivo.nome,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    if (plano.encerrado)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => setState(() {
                            _selecionado = _ativo;
                            _semana = _ativo?.proximo(agora)?.semana ?? 1;
                            _filtro = 'Todos';
                          }),
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: verdeStrider,
                          ),
                          label: TextoStrider(
                            _ativo == null
                                ? 'Voltar para planilhas'
                                : 'Voltar para planilha ativa',
                          ),
                        ),
                      ),
                    if (proximo != null) ...[
                      const SizedBox(height: 12),
                      PremiumCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextoStrider(
                              'PRÓXIMO TREINO',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: const Color(0xFFC7C7C7)),
                            ),
                            const SizedBox(height: 4),
                            TextoStrider(
                              proximo.tipo,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${dataPlanilha(proximo.data, context)}, ${horaPlanilha(TimeOfDay.fromDateTime(proximo.data))} · ${metaSessao(proximo.segundosPrevistos, proximo.kmPrevistos)}',
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: () => _abrirTreino(plano, proximo),
                              style: FilledButton.styleFrom(
                                backgroundColor: verdeStrider,
                                foregroundColor: Colors.black,
                              ),
                              icon: const Icon(Icons.directions_run_rounded),
                              label: const TextoStrider('Ver treino'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _GrupoAcoesPlanilha(
                      acoes: [
                        _AcaoPlanilha(
                          icone: Icons.calendar_month_outlined,
                          rotulo: 'Agenda',
                          onTap: () => _abrirAgenda(
                            plano,
                            plano.encerrado ? inicio ?? agora : agora,
                          ),
                        ),
                        _AcaoPlanilha(
                          icone: Icons.show_chart_rounded,
                          rotulo: 'Progresso',
                          onTap: () => _abrirProgresso(plano, inicio ?? agora),
                        ),
                        if (!plano.encerrado)
                          _AcaoPlanilha(
                            icone: Icons.notifications_outlined,
                            rotulo: 'Avisos',
                            onTap: _salvandoAvisos
                                ? null
                                : () => _abrirAvisos(plano),
                          ),
                        _AcaoPlanilha(
                          icone: Icons.folder_outlined,
                          rotulo: 'Histórico',
                          onTap: _abrirHistorico,
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: TextoStrider(
                            'Sua semana',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _filtrarTreinos(plano),
                          icon: const Icon(
                            Icons.tune_rounded,
                            color: verdeStrider,
                          ),
                          label: const TextoStrider('Filtrar'),
                        ),
                      ],
                    ),
                    if (_filtro != 'Todos')
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          EstadoTreinoPlanilha(_filtro),
                          TextButton.icon(
                            onPressed: () => setState(() => _filtro = 'Todos'),
                            icon: const Icon(Icons.close_rounded, size: 17),
                            label: const TextoStrider('Limpar filtro'),
                          ),
                        ],
                      ),
                    if (inicio != null)
                      _SemanaPlanilha(
                        plano: plano,
                        inicio: inicio,
                        agora: agora,
                        proximo: proximo,
                        agenda: (data) => _abrirAgenda(plano, data),
                        anterior: _semana > 1
                            ? () => setState(() => _semana--)
                            : null,
                        seguinte: _semana < plano.objetivo.semanas
                            ? () => setState(() => _semana++)
                            : null,
                      ),
                    if (proporAjustes(plano, agora, retomada: true).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: PremiumCard(
                          accent: StriderUI.emphasis,
                          padding: EdgeInsets.zero,
                          child: ListTile(
                            leading: const Icon(
                              Icons.event_repeat_outlined,
                              color: StriderUI.emphasis,
                            ),
                            title: const TextoStrider('Revisar minha semana'),
                            subtitle: const TextoStrider(
                              'Veja uma opção de retomada para os próximos treinos.',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () =>
                                _sugerirAjuste(context, plano, retomada: true),
                          ),
                        ),
                      ),
                    if (_filtro != 'Todos' &&
                        !(treinos ?? const <TreinoPlanilha>[]).any(
                          (t) => t.estado(agora) == _filtro,
                        ))
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: TextoStrider('Nenhum treino neste filtro.'),
                      ),
                    if (inicio != null)
                      for (final dia in diasDaSemana(inicio))
                        DiaAgendaPlanilha(
                          dia: dia,
                          plano: plano,
                          agora: agora,
                          filtro: _filtro,
                          abrir: (t) => _abrirTreino(plano, t),
                          reagendar: (t) =>
                              podeOferecerReagendamento(plano, t, agora)
                              ? () => _reagendar(context, plano, t)
                              : null,
                        ),
                    if (proximo == null && !plano.encerrado)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          '${mensagemStrider(context, 'Fim do calendário')} · ${mensagemStrider(context, '{done} de {total} sessões concluídas', {'done': plano.treinos.where((t) => t.concluido).length, 'total': plano.treinos.length})}',
                        ),
                      ),
                    if (!plano.encerrado) ...[
                      TextButton(
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const TextoStrider('Encerrar planilha?'),
                              content: const TextoStrider(
                                'As sessões já feitas ficam no histórico. Os próximos lembretes serão cancelados.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const TextoStrider('Voltar'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const TextoStrider('Encerrar'),
                                ),
                              ],
                            ),
                          );
                          if (ok != true || !mounted) return;
                          setState(() {
                            plano.encerrado = true;
                            _selecionado = null;
                          });
                          await _salvar(plano);
                        },
                        child: const TextoStrider('Encerrar planilha'),
                      ),
                    ],
                  ],
                  if (_acesso &&
                      plano == null &&
                      _planos.any((p) => p.encerrado)) ...[
                    const SizedBox(height: 14),
                    _GrupoAcoesPlanilha(
                      acoes: [
                        _AcaoPlanilha(
                          icone: Icons.folder_outlined,
                          rotulo: 'Histórico',
                          onTap: _abrirHistorico,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _AcaoPlanilha extends StatelessWidget {
  const _AcaoPlanilha({
    required this.icone,
    required this.rotulo,
    required this.onTap,
    this.subtitulo,
  });

  final IconData icone;
  final String rotulo;
  final Widget? subtitulo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
    minTileHeight: 52,
    leading: Icon(icone, color: verdeStrider, size: 23),
    title: TextoStrider(rotulo),
    subtitle: subtitulo,
    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
    enabled: onTap != null,
    onTap: onTap,
  );
}

class _GrupoAcoesPlanilha extends StatelessWidget {
  const _GrupoAcoesPlanilha({required this.acoes});
  final List<_AcaoPlanilha> acoes;

  @override
  Widget build(BuildContext context) => Material(
    color: StriderUI.surface,
    borderRadius: BorderRadius.circular(18),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (indice, acao) in acoes.indexed) ...[
          if (indice > 0) const Divider(height: 1, indent: 52, endIndent: 14),
          acao,
        ],
      ],
    ),
  );
}

class _PainelPlanilha extends StatelessWidget {
  const _PainelPlanilha({
    required this.titulo,
    required this.icone,
    required this.children,
  });
  final String titulo;
  final IconData icone;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icone, color: verdeStrider),
              const SizedBox(width: 10),
              Expanded(
                child: TextoStrider(
                  titulo,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    ),
  );
}

class _FiltroTreinos extends StatefulWidget {
  const _FiltroTreinos({
    required this.semanas,
    required this.semanaInicial,
    required this.estadoInicial,
  });
  final int semanas, semanaInicial;
  final String estadoInicial;

  @override
  State<_FiltroTreinos> createState() => _FiltroTreinosState();
}

class _FiltroTreinosState extends State<_FiltroTreinos> {
  late int _semana = widget.semanaInicial;
  late String _estado = widget.estadoInicial;

  @override
  Widget build(BuildContext context) => _PainelPlanilha(
    titulo: 'Filtrar treinos',
    icone: Icons.tune_rounded,
    children: [
      DropdownButtonFormField<int>(
        initialValue: _semana,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: mensagemStrider(context, 'Semana'),
          prefixIcon: const Icon(
            Icons.calendar_today_outlined,
            color: verdeStrider,
          ),
        ),
        items: [
          for (var i = 1; i <= widget.semanas; i++)
            DropdownMenuItem(
              value: i,
              child: Text(
                mensagemStrider(context, 'Semana {number}', {'number': i}),
              ),
            ),
        ],
        onChanged: (semana) {
          if (semana != null) setState(() => _semana = semana);
        },
      ),
      const SizedBox(height: 8),
      for (final (rotulo, icone) in const [
        ('Todos', Icons.list_alt_rounded),
        ('Agendado', Icons.directions_run_rounded),
        ('Concluído', Icons.check_rounded),
        ('Parcial', Icons.timelapse_rounded),
        ('Não realizado', Icons.close_rounded),
      ])
        ListTile(
          contentPadding: EdgeInsets.zero,
          minTileHeight: 48,
          selected: _estado == rotulo,
          selectedColor: verdeStrider,
          iconColor: StriderUI.secondary,
          leading: Icon(icone, size: 21),
          trailing: _estado == rotulo
              ? const Icon(Icons.check_circle_outline)
              : null,
          title: TextoStrider(rotulo),
          onTap: () => setState(() => _estado = rotulo),
        ),
      const SizedBox(height: 8),
      FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: verdeStrider,
          foregroundColor: Colors.black,
        ),
        onPressed: () =>
            Navigator.pop(context, (semana: _semana, estado: _estado)),
        icon: const Icon(Icons.check_rounded),
        label: const TextoStrider('Aplicar filtros'),
      ),
    ],
  );
}

class _AvisosPlanilha extends StatefulWidget {
  const _AvisosPlanilha({
    required this.lembretesIniciais,
    required this.salvar,
  });

  final bool lembretesIniciais;
  final Future<bool> Function(bool valor) salvar;

  @override
  State<_AvisosPlanilha> createState() => _AvisosPlanilhaState();
}

class _AvisosPlanilhaState extends State<_AvisosPlanilha> {
  late bool _lembretes = widget.lembretesIniciais;
  bool _salvando = false, _falhou = false;
  String? _mensagem;

  Future<void> _alterar(bool valor) async {
    if (_salvando) return;
    setState(() {
      _salvando = true;
      _mensagem = null;
    });
    try {
      final sincronizou = await widget.salvar(valor);
      if (!mounted) return;
      setState(() {
        _lembretes = valor;
        _falhou = false;
        _mensagem = sincronizou
            ? null
            : 'Salvo neste aparelho. Os lembretes serão atualizados ao sincronizar.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _falhou = true;
        _mensagem = 'Não foi possível salvar os lembretes. Tente novamente.';
      });
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) => _PainelPlanilha(
    titulo: 'Avisos',
    icone: Icons.notifications_outlined,
    children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: const Icon(Icons.alarm_outlined, color: verdeStrider),
        title: const TextoStrider('Lembretes dos treinos'),
        subtitle: const TextoStrider(
          'Avisos na Central e no celular, se autorizado.',
        ),
        value: _lembretes,
        onChanged: _salvando ? null : _alterar,
      ),
      if (_salvando) const LinearProgressIndicator(),
      if (_mensagem != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(
            liveRegion: true,
            child: TextoStrider(
              _mensagem!,
              style: TextStyle(
                color: _falhou ? Colors.redAccent : StriderUI.secondary,
              ),
            ),
          ),
        ),
      const Divider(),
      const Padding(
        padding: EdgeInsets.only(top: 6, bottom: 4),
        child: TextoStrider(
          'Configurar avisos no celular',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      const PreferenciaNotificacoes(contentPadding: EdgeInsets.zero),
    ],
  );
}

class _AcessoPlanilha extends StatelessWidget {
  const _AcessoPlanilha({
    required this.preco,
    required this.comprar,
    required this.verPro,
    required this.mostrarRestaurar,
    required this.restaurar,
  });

  final String? preco;
  final VoidCallback? comprar, verPro, restaurar;
  final bool mostrarRestaurar;

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: _IconePlanilha(Icons.calendar_month_rounded, 48)),
        const SizedBox(height: 12),
        TextoStrider(
          'Treine para o seu objetivo',
          textAlign: TextAlign.center,
          style: texto.headlineMedium,
        ),
        const SizedBox(height: 8),
        const TextoStrider(
          'Siga cada etapa no GPS com o Coach de Voz.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        for (final (icone, titulo) in const [
          (Icons.directions_run_rounded, 'Treinos para o seu objetivo'),
          (Icons.notifications_none_rounded, 'Lembretes de treino'),
          (Icons.bar_chart_rounded, 'Progresso e feedback'),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Row(
              children: [
                _IconePlanilha(icone),
                const SizedBox(width: 12),
                Expanded(child: TextoStrider(titulo, style: texto.bodyLarge)),
              ],
            ),
          ),
        const SizedBox(height: 24),
        PremiumCard(
          accent: const Color(0xFFC4C4C4),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                preco ?? r'R$ 14,90',
                textAlign: TextAlign.center,
                style: texto.headlineMedium?.copyWith(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                ),
              ),
              TextoStrider(
                preco == null ? 'Preço de referência' : 'Compra única',
                textAlign: TextAlign.center,
                style: texto.bodySmall,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: comprar,
                child: TextoStrider(
                  preco == null ? 'Compra indisponível' : 'Comprar planilha',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            const TextoStrider('Disponível no PRO 2'),
            TextButton(
              onPressed: verPro,
              child: const TextoStrider('Ver PRO 2'),
            ),
          ],
        ),
        if (mostrarRestaurar)
          Center(
            child: TextButton(
              onPressed: restaurar,
              child: const TextoStrider('Restaurar compras'),
            ),
          ),
      ],
    );
  }
}

class _IconePlanilha extends StatelessWidget {
  const _IconePlanilha(this.icone, [this.tamanho = 26]);

  final IconData icone;
  final double tamanho;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFEAEAEA), Color(0xFFB3B3B3), Color(0xFF5D5D5D)],
      ).createShader(bounds),
      child: Icon(
        icone,
        size: tamanho,
        color: Colors.white,
        shadows: const [Shadow(color: Color(0x66000000), offset: Offset(0, 2))],
      ),
    ),
  );
}

class _SemanaPlanilha extends StatelessWidget {
  const _SemanaPlanilha({
    required this.plano,
    required this.inicio,
    required this.agora,
    required this.proximo,
    required this.agenda,
    required this.anterior,
    required this.seguinte,
  });
  final PlanoTreino plano;
  final DateTime inicio, agora;
  final TreinoPlanilha? proximo;
  final ValueChanged<DateTime> agenda;
  final VoidCallback? anterior, seguinte;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          IconButton(
            tooltip: mensagemStrider(context, 'Semana anterior'),
            onPressed: anterior,
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(
              faixaDaSemana(context, inicio),
              textAlign: TextAlign.center,
            ),
          ),
          IconButton(
            tooltip: mensagemStrider(context, 'Próxima semana'),
            onPressed: seguinte,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      GradeAgendaPlanilha(
        plano: plano,
        dias: diasDaSemana(inicio),
        agora: agora,
        selecionado: proximo == null ? null : diaPlanilha(proximo!.data),
        aoSelecionar: agenda,
      ),
    ],
  );
}

class _ConfigurarPlanilha extends StatefulWidget {
  const _ConfigurarPlanilha({required this.kmSemana});
  final double kmSemana;
  @override
  State<_ConfigurarPlanilha> createState() => _ConfigurarPlanilhaState();
}

class _ConfigurarPlanilhaState extends State<_ConfigurarPlanilha> {
  ObjetivoPlanilha _objetivo = ObjetivoPlanilha.cinco;
  final _dias = <int>{2, 4, 7};
  final _meta = TextEditingController();
  int _minutos = 10;
  DateTime? _prova;
  TimeOfDay _hora = const TimeOfDay(hour: 8, minute: 0);
  PlanoTreino? _previa;
  bool _avisoLido = false, _lembretes = true;
  String? _erro;
  @override
  void dispose() {
    _meta.dispose();
    super.dispose();
  }

  void _montar() {
    try {
      final plano = montarPlanilha(
        id: const Uuid().v4(),
        objetivo: _objetivo,
        dias: _dias,
        inicio: DateTime.now(),
        hora: _hora.hour,
        minuto: _hora.minute,
        kmSemana: widget.kmSemana,
        minutosConfortaveis: _minutos,
        metaMensal: double.tryParse(_meta.text.replaceAll(',', '.')),
        prova: _prova,
      );
      setState(() {
        _previa = plano;
        _erro = null;
      });
    } on FormatException catch (e) {
      setState(() => _erro = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final previa = _previa;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          previa == null ? 'Montar minha planilha' : 'Revisar planilha',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (previa == null) ...[
            PremiumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextoStrider(
                    'Seu objetivo',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  DropdownButton<ObjetivoPlanilha>(
                    isExpanded: true,
                    value: _objetivo,
                    onChanged: (v) =>
                        setState(() => _objetivo = v ?? _objetivo),
                    items: [
                      for (final o in ObjetivoPlanilha.values)
                        DropdownMenuItem(value: o, child: TextoStrider(o.nome)),
                    ],
                  ),
                  if (_objetivo == ObjetivoPlanilha.mensal)
                    TextField(
                      controller: _meta,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Meta mensal em km',
                      ),
                    ),
                  TextButton.icon(
                    icon: const Icon(Icons.event_outlined),
                    onPressed: () async {
                      final agora = DateTime.now();
                      final data = await escolherDataPlanilha(
                        context,
                        firstDate: agora,
                        lastDate: agora.add(const Duration(days: 730)),
                      );
                      if (mounted && data != null) {
                        setState(() => _prova = data);
                      }
                    },
                    label: Text(
                      _prova == null
                          ? 'Adicionar data-alvo (opcional)'
                          : dataPlanilha(_prova!, context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            PremiumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextoStrider(
                    'Dias disponíveis',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (i, dia) in [
                        'Seg',
                        'Ter',
                        'Qua',
                        'Qui',
                        'Sex',
                        'Sáb',
                        'Dom',
                      ].indexed)
                        FilterChip(
                          label: Text(dia),
                          selected: _dias.contains(i + 1),
                          onSelected: (v) => setState(() {
                            if (v) {
                              _dias.add(i + 1);
                            } else {
                              _dias.remove(i + 1);
                            }
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const TextoStrider(
                    'Quanto tempo você já corre confortavelmente?',
                  ),
                  DropdownButton<int>(
                    value: _minutos,
                    isExpanded: true,
                    items: [
                      for (final i in [10, 20, 30, 45, 60])
                        DropdownMenuItem(
                          value: i,
                          child: Text(
                            i == 10 ? 'Até 10 minutos' : '$i minutos',
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _minutos = v ?? _minutos),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.notifications_outlined),
                    onPressed: () async {
                      final hora = await escolherHoraPlanilha(context, _hora);
                      if (mounted && hora != null) setState(() => _hora = hora);
                    },
                    label: Text('Horário do treino · ${horaPlanilha(_hora)}'),
                  ),
                ],
              ),
            ),
            if (_erro != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _erro!,
                  style: const TextStyle(color: StriderUI.emphasis),
                ),
              ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _montar,
              child: const TextoStrider('Montar minha planilha'),
            ),
          ] else ...[
            Text(
              previa.objetivo.nome,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            for (final t in previa.treinos.where(
              (t) => t.semana == previa.treinos.first.semana,
            ))
              ListTile(
                leading: const Icon(Icons.directions_run),
                title: TextoStrider(t.tipo),
                subtitle: Text(dataPlanilha(t.data, context)),
              ),
            const SizedBox(height: 10),
            const TextoStrider(
              'As Planilhas Strider orientam atividades de condicionamento físico. Para dúvidas sobre sua saúde, lesões ou adequação ao exercício, procure orientação profissional antes de iniciar.',
            ),
            CheckboxListTile(
              value: _avisoLido,
              title: const TextoStrider('Li o aviso de atividade física'),
              onChanged: (v) => setState(() => _avisoLido = v == true),
            ),
            SwitchListTile(
              value: _lembretes,
              title: const TextoStrider('Lembretes do treino'),
              onChanged: (v) => setState(() => _lembretes = v),
            ),
            FilledButton(
              onPressed: !_avisoLido
                  ? null
                  : () {
                      previa.lembretes = _lembretes;
                      Navigator.pop(context, previa);
                    },
              child: const TextoStrider('Ativar planilha'),
            ),
            TextButton(
              onPressed: () => setState(() => _previa = null),
              child: const TextoStrider('Alterar configuração'),
            ),
          ],
        ],
      ),
    );
  }
}

class _FichaTreino extends StatefulWidget {
  const _FichaTreino({
    required this.treino,
    required this.podeIniciar,
    this.iniciar,
    this.reagendar,
    this.pular,
    required this.podeAjustar,
    required this.ajustar,
    required this.podeMoverProximo,
    required this.reagendarProximo,
    required this.avaliar,
  });
  final TreinoPlanilha treino;
  final bool podeIniciar;
  final Future<void> Function()? iniciar;
  final Future<bool> Function()? reagendar;
  final Future<void> Function()? pular;
  final bool Function() podeAjustar, podeMoverProximo;
  final Future<void> Function() ajustar, reagendarProximo;
  final Future<void> Function(String?, MotivoTreino?) avaliar;
  @override
  State<_FichaTreino> createState() => _FichaTreinoState();
}

class _FichaTreinoState extends State<_FichaTreino> {
  bool _ocupado = false;
  late bool _editando =
      widget.treino.esforco == null && widget.treino.motivo == null;
  late String? _esforco = widget.treino.esforco;
  late MotivoTreino? _motivo = MotivoTreino.values
      .where((m) => m.name == widget.treino.motivo)
      .firstOrNull;

  Future<void> _executar(Future<void> Function() acao) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      await acao();
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _detalhes() async {
    Map<String, dynamic>? corrida;
    try {
      final corridas = await ServicoArmazenamento.carregarCorridas();
      corrida = corridas
          .where((c) => c['id'] == widget.treino.atividadeId)
          .firstOrNull;
    } catch (_) {
      // A ficha mantém as métricas salvas mesmo sem o registro GPS local.
    }
    if (!mounted) return;
    if (corrida == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextoStrider(
            'Os detalhes desta atividade ainda não estão disponíveis neste aparelho.',
          ),
        ),
      );
      return;
    }
    final atividade = corrida;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => DetalhesCorrida(atividade)),
    );
  }

  Widget _etapas(TreinoPlanilha treino) => PremiumCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextoStrider(
          treino.iniciado ? 'Etapas do treino' : 'Como vai ser',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        for (final (i, etapa) in treino.etapas.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PremiumCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                minLeadingWidth: 28,
                leading: i < (treino.concluidas ?? 0)
                    ? const SeloTreinoConcluido(tamanho: 28)
                    : CircleAvatar(
                        radius: 14,
                        backgroundColor: StriderUI.surfaceRaised,
                        child: Text(
                          '${i + 1}',
                          style: StriderUI.number.copyWith(fontSize: 14),
                        ),
                      ),
                title: TextoStrider(etapa.nome),
                subtitle: Text(metaSessao(etapa.segundos, etapa.km)),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _feedback(TreinoPlanilha treino) {
    final tema = Theme.of(context).textTheme;
    final avaliacao = switch (treino.esforco) {
      'Adequado' => 'Na medida',
      final value => value,
    };
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextoStrider('Como foi o treino?', style: tema.titleLarge),
          if (_editando) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final (valor, rotulo) in [
                  ('Leve', 'Leve'),
                  ('Adequado', 'Na medida'),
                  ('Pesado', 'Pesado'),
                ])
                  ChoiceChip(
                    label: TextoStrider(rotulo),
                    selected: _esforco == valor,
                    onSelected: _ocupado
                        ? null
                        : (v) => setState(() => _esforco = v ? valor : null),
                  ),
              ],
            ),
            if (!treino.concluido) ...[
              const SizedBox(height: 8),
              const TextoStrider('Por que parou? (opcional)'),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final motivo in MotivoTreino.values)
                    ChoiceChip(
                      label: TextoStrider(motivo.rotulo),
                      selected: _motivo == motivo,
                      onSelected: _ocupado
                          ? null
                          : (v) => setState(() => _motivo = v ? motivo : null),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _ocupado || (_esforco == null && _motivo == null)
                  ? null
                  : () => _executar(() async {
                      await widget.avaliar(_esforco, _motivo);
                      if (mounted) setState(() => _editando = false);
                    }),
              child: const TextoStrider('Salvar feedback'),
            ),
            TextButton(
              onPressed: _ocupado
                  ? null
                  : () => setState(() {
                      _editando = false;
                      _esforco = treino.esforco;
                      _motivo = MotivoTreino.values
                          .where((m) => m.name == treino.motivo)
                          .firstOrNull;
                    }),
              child: const TextoStrider('Agora não'),
            ),
          ] else ...[
            if (avaliacao != null)
              Text(
                mensagemStrider(context, 'Esforço · {effort}', {
                  'effort': mensagemStrider(context, avaliacao),
                }),
              ),
            if (_motivo case final motivo?)
              Text(
                mensagemStrider(context, 'Motivo · {reason}', {
                  'reason': mensagemStrider(context, motivo.rotulo),
                }),
              ),
            TextButton(
              onPressed: _ocupado
                  ? null
                  : () => setState(() => _editando = true),
              child: TextoStrider(
                avaliacao != null || _motivo != null
                    ? 'Editar feedback'
                    : 'Avaliar treino',
              ),
            ),
            if (widget.podeAjustar()) ...[
              const TextoStrider('O próximo treino pode ficar mais leve.'),
              OutlinedButton(
                onPressed: _ocupado ? null : () => _executar(widget.ajustar),
                child: const TextoStrider('Ver ajuste sugerido'),
              ),
            ],
            if (treino.motivo == MotivoTreino.tempo.name &&
                widget.podeMoverProximo())
              OutlinedButton(
                onPressed: _ocupado
                    ? null
                    : () => _executar(widget.reagendarProximo),
                child: const TextoStrider(
                  'Escolher outro horário para o próximo',
                ),
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final treino = widget.treino;
    final agora = DateTime.now();
    final estado = treino.estado(agora);
    final tema = Theme.of(context).textTheme;
    final km = treino.km;
    final segundos = treino.segundos;
    final alvo = metaSessao(treino.segundosPrevistos, treino.kmPrevistos);
    final feitas = (treino.concluidas ?? 0).clamp(0, treino.etapas.length);
    final temAcoes = !treino.iniciado && widget.podeIniciar && !treino.pulado;
    return Scaffold(
      appBar: AppBar(
        title: TextoStrider(
          treino.iniciado ? 'Resumo do treino' : 'Treino da planilha',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          PremiumCard(
            accent: treino.iniciado && !treino.concluido
                ? StriderUI.emphasis
                : StriderUI.primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (treino.concluido)
                      const SeloTreinoConcluido(tamanho: 48)
                    else
                      Icon(
                        treino.iniciado
                            ? Icons.timelapse
                            : Icons.directions_run_rounded,
                        color: StriderUI.emphasis,
                        size: 36,
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (treino.iniciado)
                            TextoStrider(
                              treino.concluido
                                  ? 'Treino concluído'
                                  : 'Treino parcial',
                              style: tema.headlineSmall,
                            ),
                          TextoStrider(
                            treino.tipo,
                            style: treino.iniciado
                                ? tema.titleMedium
                                : tema.headlineMedium,
                          ),
                          Text(
                            '${dataPlanilha(treino.data, context)} · ${horaPlanilha(TimeOfDay.fromDateTime(treino.data))}',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (treino.iniciado) ...[
                  const SizedBox(height: 14),
                  Table(
                    defaultVerticalAlignment: TableCellVerticalAlignment.top,
                    children: [
                      for (final linha in [
                        [
                          (
                            Icons.straighten_rounded,
                            'Distância',
                            km == null ? '—' : kmPlanilha(km, context),
                          ),
                          (
                            Icons.timer_outlined,
                            'Tempo',
                            segundos == null ? '—' : _duracaoSessao(segundos),
                          ),
                        ],
                        [
                          (
                            Icons.speed_rounded,
                            'Ritmo médio',
                            paceTexto(
                              km != null && km > 0 && segundos != null
                                  ? segundos / km
                                  : null,
                            ),
                          ),
                          (
                            Icons.checklist_rounded,
                            'Etapas',
                            '$feitas/${treino.etapas.length}',
                          ),
                        ],
                      ])
                        TableRow(
                          children: [
                            for (final (icone, rotulo, valor) in linha)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  0,
                                  0,
                                  10,
                                  14,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(icone, color: verdeStrider, size: 20),
                                    const SizedBox(height: 4),
                                    Metrica(
                                      valor,
                                      rotulo,
                                      estiloValor: StriderUI.number.copyWith(
                                        fontSize: 22,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                  TextButton.icon(
                    onPressed: _ocupado ? null : () => _executar(_detalhes),
                    icon: const Icon(
                      Icons.insights_outlined,
                      color: verdeStrider,
                    ),
                    label: const TextoStrider('Ver atividade completa'),
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  Text(
                    mensagemStrider(context, '{status} · {target}', {
                      'status': mensagemStrider(context, estado),
                      'target': alvo,
                    }),
                  ),
                  TextoStrider(
                    treino.tipo == 'Fartlek' || treino.tipo == 'Intervalado'
                        ? 'Alterne o esforço conforme as etapas.'
                        : 'Siga o ritmo indicado nas etapas.',
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          SobreTreinoPlanilha(tipo: treino.tipo),
          const SizedBox(height: 12),
          if (treino.iniciado) ...[
            _feedback(treino),
            const SizedBox(height: 12),
            PremiumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextoStrider('Planejado × Realizado', style: tema.titleLarge),
                  const SizedBox(height: 8),
                  Text(
                    mensagemStrider(context, 'Planejado · {target}', {
                      'target': alvo,
                    }),
                  ),
                  Text(
                    mensagemStrider(
                      context,
                      'Realizado · {time} · {distance}',
                      {
                        'time': segundos == null
                            ? '—'
                            : _duracaoSessao(segundos),
                        'distance': km == null ? '—' : kmPlanilha(km, context),
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          _etapas(treino),
          if (temAcoes) ...[
            const SizedBox(height: 12),
            const PremiumCard(
              padding: EdgeInsets.zero,
              child: PreferenciaCoachVoz(),
            ),
            if (estado == 'Não realizado')
              TextButton(
                onPressed: _ocupado || widget.pular == null
                    ? null
                    : () => _executar(widget.pular!),
                child: const TextoStrider('Manter como não realizado'),
              ),
          ],
        ],
      ),
      bottomNavigationBar: !temAcoes
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(18, 8, 18, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: _ocupado || widget.iniciar == null
                        ? null
                        : () => _executar(widget.iniciar!),
                    child: const TextoStrider('Iniciar treino'),
                  ),
                  TextButton(
                    onPressed: _ocupado || widget.reagendar == null
                        ? null
                        : () => _executar(() async {
                            await widget.reagendar!();
                          }),
                    child: const TextoStrider('Reagendar'),
                  ),
                ],
              ),
            ),
    );
  }
}
