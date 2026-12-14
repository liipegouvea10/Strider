import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';

import '../ui/strider_ui.dart';

const _meses = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

String dataPlanilha(DateTime data, [BuildContext? context]) {
  final idioma = context == null ? null : IdiomaInterface.de(context);
  if (idioma == null || idioma.languageCode == 'pt') {
    return '${data.day} de ${_meses[data.month - 1]}';
  }
  return DateFormat.MMMMd(idioma.toString()).format(data);
}

String horaPlanilha(TimeOfDay hora) =>
    '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}';
String kmPlanilha(double km, [BuildContext? context]) {
  if (context == null) {
    return '${km.toStringAsFixed(2).replaceAll('.', ',')} km';
  }
  final locale = IdiomaInterface.de(context).toString();
  return '${NumberFormat.decimalPatternDigits(locale: locale, decimalDigits: 2).format(km)} km';
}

class SeletorPeriodoPlanilha<T> extends StatelessWidget {
  const SeletorPeriodoPlanilha({
    super.key,
    required this.opcoes,
    required this.selecionado,
    required this.aoSelecionar,
  });

  final Map<T, String> opcoes;
  final T selecionado;
  final ValueChanged<T> aoSelecionar;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limites) {
      if (limites.maxWidth < 300 ||
          MediaQuery.textScalerOf(context).scale(14) > 18) {
        return Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final opcao in opcoes.entries)
              ChoiceChip(
                label: TextoStrider(opcao.value),
                selected: selecionado == opcao.key,
                onSelected: (_) => aoSelecionar(opcao.key),
              ),
          ],
        );
      }
      return SegmentedButton<T>(
        expandedInsets: EdgeInsets.zero,
        segments: [
          for (final opcao in opcoes.entries)
            ButtonSegment(
              value: opcao.key,
              label: TextoStrider(opcao.value, textAlign: TextAlign.center),
            ),
        ],
        selected: {selecionado},
        showSelectedIcon: false,
        style: ButtonStyle(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (estados) => estados.contains(WidgetState.selected)
                ? StriderUI.selectedSurface
                : StriderUI.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (estados) => estados.contains(WidgetState.selected)
                ? StriderUI.activeText
                : Colors.white,
          ),
          side: const WidgetStatePropertyAll(
            BorderSide(color: StriderUI.outlineSuave, width: .65),
          ),
        ),
        onSelectionChanged: (valores) => aoSelecionar(valores.single),
      );
    },
  );
}

Future<DateTime?> escolherDataPlanilha(
  BuildContext context, {
  DateTime? initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) => showDatePicker(
  context: context,
  initialDate: initialDate,
  firstDate: firstDate,
  lastDate: lastDate,
  builder: (context, child) => Localizations.override(
    context: context,
    locale: IdiomaInterface.de(context),
    delegates: GlobalMaterialLocalizations.delegates,
    child: child,
  ),
);

Future<TimeOfDay?> escolherHoraPlanilha(
  BuildContext context,
  TimeOfDay atual,
) => Navigator.of(context).push<TimeOfDay>(
  MaterialPageRoute(builder: (_) => SeletorHorarioPlanilha(atual: atual)),
);

enum _Periodo {
  manha('Manhã', 6, 12),
  tarde('Tarde', 12, 18),
  noite('Noite', 18, 30);

  const _Periodo(this.nome, this.inicio, this.fim);
  final String nome;
  final int inicio, fim;

  int ordem(int minutos) => (minutos - inicio * 60) % 1440;
  bool inclui(TimeOfDay hora) => ordem(hora.hour * 60) < (fim - inicio) * 60;
}

class SeletorHorarioPlanilha extends StatefulWidget {
  const SeletorHorarioPlanilha({super.key, required this.atual});
  final TimeOfDay atual;

  @override
  State<SeletorHorarioPlanilha> createState() => _SeletorHorarioPlanilhaState();
}

class _SeletorHorarioPlanilhaState extends State<SeletorHorarioPlanilha> {
  late var _hora = widget.atual;
  late var _periodo = _Periodo.values.firstWhere((p) => p.inclui(_hora));

  Future<void> _digitarHorario() async {
    final hora = await showTimePicker(
      context: context,
      initialTime: _hora,
      initialEntryMode: TimePickerEntryMode.inputOnly,
      builder: (context, child) => Localizations.override(
        context: context,
        locale: IdiomaInterface.de(context),
        delegates: GlobalMaterialLocalizations.delegates,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
      ),
    );
    if (hora == null || !mounted) return;
    setState(() {
      _hora = hora;
      _periodo = _Periodo.values.firstWhere((p) => p.inclui(hora));
    });
  }

  @override
  Widget build(BuildContext context) {
    final minutos = <int>{
      for (var h = _periodo.inicio; h < _periodo.fim; h++) ...[
        h % 24 * 60,
        h % 24 * 60 + 30,
      ],
      if (_periodo.inclui(widget.atual))
        widget.atual.hour * 60 + widget.atual.minute,
      if (_periodo.inclui(_hora)) _hora.hour * 60 + _hora.minute,
    }.toList()..sort((a, b) => _periodo.ordem(a).compareTo(_periodo.ordem(b)));

    return Scaffold(
      appBar: AppBar(title: const TextoStrider('Horário do treino')),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextoStrider(
              'Qual horário você pode treinar?',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final periodo in _Periodo.values)
                  ChoiceChip(
                    label: TextoStrider(periodo.nome),
                    selected: periodo == _periodo,
                    onSelected: (_) {
                      if (periodo != _periodo) {
                        setState(() => _periodo = periodo);
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _HorasPeriodo(
                key: ValueKey((_periodo, minutos.length)),
                minutos: minutos,
                selecionada: _hora,
                escolher: (hora) => setState(() => _hora = hora),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 8, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextButton(
              onPressed: _digitarHorario,
              child: const TextoStrider('Digitar outro horário'),
            ),
            FilledButton(
              onPressed: _periodo.inclui(_hora)
                  ? () => Navigator.pop(context, _hora)
                  : null,
              child: const TextoStrider('Confirmar horário'),
            ),
          ],
        ),
      ),
    );
  }
}

class _HorasPeriodo extends StatefulWidget {
  const _HorasPeriodo({
    super.key,
    required this.minutos,
    required this.selecionada,
    required this.escolher,
  });
  final List<int> minutos;
  final TimeOfDay selecionada;
  final ValueChanged<TimeOfDay> escolher;

  @override
  State<_HorasPeriodo> createState() => _HorasPeriodoState();
}

class _HorasPeriodoState extends State<_HorasPeriodo> {
  late final _scroll = ScrollController(initialScrollOffset: _inicio);

  double get _altura =>
      MediaQuery.textScalerOf(context).scale(26).clamp(26.0, 84.0) + 36;

  double get _inicio {
    final selecionada =
        widget.selecionada.hour * 60 + widget.selecionada.minute;
    final indice = widget.minutos.indexOf(selecionada);
    // Ao voltar para a aba, deixe visíveis também os horários anteriores.
    return (indice - 2).clamp(0, widget.minutos.length - 1) * _altura;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView.builder(
    controller: _scroll,
    itemExtent: _altura,
    itemCount: widget.minutos.length,
    itemBuilder: (context, index) {
      final valor = widget.minutos[index];
      final hora = TimeOfDay(hour: valor ~/ 60, minute: valor % 60);
      final escolhida = hora == widget.selecionada;
      return Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: PremiumCard(
          padding: EdgeInsets.zero,
          gradientColors: escolhida
              ? const [StriderUI.selectedSurface, StriderUI.surface]
              : null,
          child: Semantics(
            selected: escolhida,
            child: ListTile(
              dense: true,
              minTileHeight: 55,
              title: Text(
                horaPlanilha(hora),
                maxLines: 1,
                style: StriderUI.number.copyWith(fontSize: 24),
              ),
              trailing: escolhida
                  ? const Icon(Icons.check, color: StriderUI.activeText)
                  : null,
              onTap: () => widget.escolher(hora),
            ),
          ),
        ),
      );
    },
  );
}

class SeloTreinoConcluido extends StatelessWidget {
  const SeloTreinoConcluido({super.key, this.tamanho = 40});
  final double tamanho;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: tamanho,
      height: tamanho,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(tamanho / 2),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [StriderUI.selectedSurface, StriderUI.surface],
        ),
        border: Border.all(color: StriderUI.activeText),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.check_rounded,
        size: tamanho * .62,
        color: StriderUI.activeText,
      ),
    ),
  );
}
