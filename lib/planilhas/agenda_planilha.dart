import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../l10n/texto_strider.dart';
import '../telas/telas_social.dart' show paceTexto, tempoAtivo;
import '../ui/strider_ui.dart';
import '../ui/emblema_boas_vindas.dart';
import '../ui/cores_strider.dart';
import 'ajuste_planilha.dart';
import 'componentes_planilha.dart';
import 'modelo_planilha.dart';

typedef AbrirTreinoAgenda = Future<void> Function(TreinoPlanilha treino);
typedef ReagendarTreinoAgenda =
    Future<bool> Function(BuildContext context, TreinoPlanilha treino);

final _formatosAgenda = (() {
  initializeDateFormatting();
  return <(String, String), DateFormat>{};
})();

String formatarDataAgenda(BuildContext context, String formato, DateTime data) {
  final idioma = IdiomaInterface.de(context).toString();
  return _formatosAgenda
      .putIfAbsent((idioma, formato), () => DateFormat(formato, idioma))
      .format(data);
}

List<DateTime> diasDaSemana(DateTime inicio) {
  final segunda = inicioSemanaPlanilha(inicio);
  return List.generate(
    7,
    (i) => DateTime(segunda.year, segunda.month, segunda.day + i),
  );
}

List<TreinoPlanilha> treinosDoDia(PlanoTreino plano, DateTime dia) =>
    plano.treinos.where((t) => diaPlanilha(t.data) == dia).toList()
      ..sort((a, b) => a.data.compareTo(b.data));

bool diaDentroDoPlano(PlanoTreino plano, DateTime dia) {
  if (plano.treinos.isEmpty) return false;
  final primeira = plano.treinos.first;
  final segunda = inicioSemanaPlanilha(primeira.data);
  final inicio = DateTime(
    segunda.year,
    segunda.month,
    segunda.day - (primeira.semana - 1) * 7,
  );
  final fim = DateTime(
    inicio.year,
    inicio.month,
    inicio.day + plano.objetivo.semanas * 7,
  );
  return !dia.isBefore(inicio) && dia.isBefore(fim);
}

String faixaDaSemana(BuildContext context, DateTime data) {
  final dias = diasDaSemana(data);
  final inicio = dias.first, fim = dias.last;
  final locale = IdiomaInterface.de(context);
  if (locale.languageCode == 'pt' && inicio.month == fim.month) {
    return '${inicio.day} a ${dataPlanilha(fim, context)}';
  }
  return '${dataPlanilha(inicio, context)} – ${dataPlanilha(fim, context)}';
}

enum MarcaAgenda {
  treino(Icons.directions_run_rounded, verdeStrider, 'Treino previsto'),
  concluido(Icons.check_rounded, StriderUI.activeText, 'Concluído'),
  falta(Icons.close_rounded, Color(0xFF959595), 'Não realizado'),
  descanso(Icons.bedtime_rounded, Color(0xFFB8B8B8), 'Descanso');

  const MarcaAgenda(this.icone, this.cor, this.rotulo);
  final IconData icone;
  final Color cor;
  final String rotulo;

  Widget simbolo(double tamanho) => this == MarcaAgenda.treino
      ? EmblemaBoasVindas(size: tamanho)
      : Icon(icone, color: cor, size: tamanho);
}

List<MarcaAgenda> marcasDoDia(
  List<TreinoPlanilha> treinos,
  DateTime agora, {
  required bool dentro,
}) {
  if (treinos.isEmpty) return dentro ? [MarcaAgenda.descanso] : [];
  return [
    if (treinos.any((t) => t.concluido)) MarcaAgenda.concluido,
    if (treinos.any((t) => t.estado(agora) == 'Não realizado'))
      MarcaAgenda.falta,
    if (treinos.any((t) => !t.concluido && t.estado(agora) != 'Não realizado'))
      MarcaAgenda.treino,
  ];
}

class GradeAgendaPlanilha extends StatelessWidget {
  const GradeAgendaPlanilha({
    super.key,
    required this.plano,
    required this.dias,
    required this.selecionado,
    required this.agora,
    required this.aoSelecionar,
    this.mensal = false,
  });
  final PlanoTreino plano;
  final List<DateTime?> dias;
  final DateTime? selecionado;
  final DateTime agora;
  final ValueChanged<DateTime> aoSelecionar;
  final bool mensal;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (mensal)
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        formatarDataAgenda(
                          context,
                          'E',
                          DateTime(2026, 1, 5 + i),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        for (var linha = 0; linha < dias.length; linha += 7)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Row(
              children: [
                for (final dia in dias.skip(linha).take(7))
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: dia == null
                          ? const SizedBox.shrink()
                          : _CelulaDia(
                              dia: dia,
                              selecionado: selecionado == dia,
                              mostrarDia: !mensal,
                              marcas: marcasDoDia(
                                treinosDoDia(plano, dia),
                                agora,
                                dentro: diaDentroDoPlano(plano, dia),
                              ),
                              onTap: () => aoSelecionar(dia),
                            ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CelulaDia extends StatelessWidget {
  const _CelulaDia({
    required this.dia,
    required this.selecionado,
    required this.mostrarDia,
    required this.marcas,
    required this.onTap,
  });
  final DateTime dia;
  final bool selecionado, mostrarDia;
  final List<MarcaAgenda> marcas;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selecionado,
      button: true,
      label: [
        formatarDataAgenda(context, DateFormat.YEAR_MONTH_WEEKDAY_DAY, dia),
        for (final marca in marcas) mensagemStrider(context, marca.rotulo),
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        clipBehavior: Clip.antiAlias,
        color: selecionado ? StriderUI.selectedSurface : StriderUI.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: selecionado
                ? StriderUI.activeText.withValues(alpha: .45)
                : StriderUI.dividerSuave,
            width: .65,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
            child: Column(
              children: [
                if (mostrarDia)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(formatarDataAgenda(context, 'E', dia)),
                  ),
                SizedBox(
                  height: 15,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [for (final marca in marcas) marca.simbolo(15)],
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${dia.day}',
                    style: StriderUI.number.copyWith(fontSize: 21),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EstadoTreinoPlanilha extends StatelessWidget {
  const EstadoTreinoPlanilha(this.estado, {super.key});
  final String estado;

  @override
  Widget build(BuildContext context) {
    final cor = switch (estado) {
      'Concluído' => MarcaAgenda.concluido.cor,
      'Não realizado' => MarcaAgenda.falta.cor,
      'Parcial' => StriderUI.emphasis,
      _ => const Color(0xFFE2E2E2),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cor.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: TextoStrider(
          estado,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: cor),
        ),
      ),
    );
  }
}

class DiaAgendaPlanilha extends StatelessWidget {
  const DiaAgendaPlanilha({
    super.key,
    required this.dia,
    required this.plano,
    required this.agora,
    required this.abrir,
    this.reagendar,
    this.filtro = 'Todos',
    this.mostrarResumo = false,
  });
  final DateTime dia, agora;
  final PlanoTreino plano;
  final AbrirTreinoAgenda abrir;
  final VoidCallback? Function(TreinoPlanilha)? reagendar;
  final String filtro;
  final bool mostrarResumo;

  @override
  Widget build(BuildContext context) {
    final treinos = treinosDoDia(plano, dia);
    final filtrados = treinos.where(
      (t) => filtro == 'Todos' || t.estado(agora) == filtro,
    );
    final data = formatarDataAgenda(
      context,
      DateFormat.ABBR_MONTH_WEEKDAY_DAY,
      dia,
    );
    if (filtrados.isEmpty &&
        (filtro != 'Todos' || !diaDentroDoPlano(plano, dia))) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: PremiumCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            if (treinos.isEmpty)
              ListTile(
                dense: true,
                leading: Icon(
                  MarcaAgenda.descanso.icone,
                  color: MarcaAgenda.descanso.cor,
                ),
                title: const TextoStrider('Descanso'),
                subtitle: Text(data),
              ),
            for (final treino in filtrados)
              ListTile(
                leading: const Icon(
                  Icons.directions_run_rounded,
                  color: Color(0xFFFFFFFF),
                ),
                title: TextoStrider(treino.tipo),
                subtitle: Wrap(
                  spacing: 7,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (!mostrarResumo) Text(data),
                    if (treino.iniciado && treino.km != null)
                      Text(kmPlanilha(treino.km!, context)),
                    if (mostrarResumo &&
                        treino.iniciado &&
                        treino.segundos != null) ...[
                      Text(tempoAtivo(treino.segundos!)),
                      if ((treino.km ?? 0) > 0 && treino.segundos! > 0)
                        Text(paceTexto(treino.segundos! / treino.km!)),
                    ],
                    if (!treino.iniciado) ...[
                      if (treino.segundosPrevistos > 0)
                        Text(tempoAtivo(treino.segundosPrevistos)),
                      if (treino.kmPrevistos > 0)
                        Text(kmPlanilha(treino.kmPrevistos, context)),
                    ],
                    EstadoTreinoPlanilha(treino.estado(agora)),
                    if (reagendar?.call(treino) case final acao?)
                      TextButton(
                        onPressed: acao,
                        child: const TextoStrider('Reagendar'),
                      ),
                  ],
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => abrir(treino),
              ),
          ],
        ),
      ),
    );
  }
}

class TelaAgendaPlanilha extends StatefulWidget {
  const TelaAgendaPlanilha({
    super.key,
    required this.plano,
    required this.dataInicial,
    required this.abrir,
    required this.reagendar,
  });
  final PlanoTreino plano;
  final DateTime dataInicial;
  final AbrirTreinoAgenda abrir;
  final ReagendarTreinoAgenda reagendar;

  @override
  State<TelaAgendaPlanilha> createState() => _TelaAgendaPlanilhaState();
}

class _TelaAgendaPlanilhaState extends State<TelaAgendaPlanilha> {
  bool _mensal = false;
  bool _reagendando = false;
  late DateTime _dia = diaPlanilha(widget.dataInicial);

  void _mover(int passo) => setState(() {
    _dia = _mensal
        ? DateTime(_dia.year, _dia.month + passo)
        : DateTime(_dia.year, _dia.month, _dia.day + passo * 7);
  });

  Future<void> _abrir(TreinoPlanilha treino) async {
    await widget.abrir(treino);
    if (mounted) setState(() {});
  }

  void _selecionar(DateTime dia) {
    setState(() => _dia = dia);
    if (_mensal) return;
    final treinos = treinosDoDia(widget.plano, dia);
    if (treinos.length == 1) _abrir(treinos.single);
  }

  Future<void> _reagendar(TreinoPlanilha treino) async {
    if (_reagendando) return;
    setState(() => _reagendando = true);
    try {
      final mudou = await widget.reagendar(context, treino);
      if (mudou && mounted) setState(() => _dia = diaPlanilha(treino.data));
    } finally {
      if (mounted) setState(() => _reagendando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hoje = DateTime.now();
    final plano = widget.plano;
    final primeiro = DateTime(_dia.year, _dia.month);
    final tamanho = DateUtils.getDaysInMonth(_dia.year, _dia.month);
    final dias = _mensal
        ? <DateTime?>[
            for (var i = 1; i < primeiro.weekday; i++) null,
            for (var i = 1; i <= tamanho; i++)
              DateTime(_dia.year, _dia.month, i),
            for (
              var i = 0;
              i < (7 - (primeiro.weekday - 1 + tamanho) % 7) % 7;
              i++
            )
              null,
          ]
        : diasDaSemana(_dia);
    final nome = _mensal
        ? formatarDataAgenda(context, DateFormat.YEAR_MONTH, _dia)
        : faixaDaSemana(context, _dia);
    final temDia = diaDentroDoPlano(plano, _dia);
    return Scaffold(
      appBar: AppBar(title: const TextoStrider('Agenda')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          SeletorPeriodoPlanilha<bool>(
            opcoes: const {false: 'Semana', true: 'Mês'},
            selecionado: _mensal,
            aoSelecionar: (mensal) => setState(() => _mensal = mensal),
          ),
          Row(
            children: [
              IconButton(
                tooltip: mensagemStrider(context, 'Período anterior'),
                onPressed: () => _mover(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  nome,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: mensagemStrider(context, 'Próximo período'),
                onPressed: () => _mover(1),
                icon: const Icon(Icons.chevron_right),
              ),
              TextButton(
                onPressed: () => setState(() => _dia = diaPlanilha(hoje)),
                child: const TextoStrider('Hoje'),
              ),
            ],
          ),
          GradeAgendaPlanilha(
            plano: plano,
            dias: dias,
            agora: hoje,
            selecionado: _dia,
            mensal: _mensal,
            aoSelecionar: _selecionar,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              for (final marca in MarcaAgenda.values)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    marca.simbolo(17),
                    const SizedBox(width: 4),
                    TextoStrider(marca.rotulo),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (_mensal)
            Text(
              formatarDataAgenda(context, DateFormat.MONTH_WEEKDAY_DAY, _dia),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          if (_mensal && !temDia && treinosDoDia(plano, _dia).isEmpty)
            const TextoStrider('Nenhum treino da planilha nesta data.')
          else
            for (final dia in _mensal ? [_dia] : dias.whereType<DateTime>())
              DiaAgendaPlanilha(
                dia: dia,
                plano: plano,
                agora: hoje,
                abrir: _abrir,
                mostrarResumo: _mensal,
                reagendar: (treino) =>
                    podeOferecerReagendamento(plano, treino, hoje) &&
                        !_reagendando
                    ? () => _reagendar(treino)
                    : null,
              ),
        ],
      ),
    );
  }
}

bool podeOferecerReagendamento(
  PlanoTreino plano,
  TreinoPlanilha treino,
  DateTime agora,
) =>
    !plano.encerrado &&
    !treino.iniciado &&
    !treino.pulado &&
    diasDaSemana(treino.data).any(
      (dia) =>
          !dia.isBefore(diaPlanilha(agora)) && plano.podeReagendar(treino, dia),
    );
