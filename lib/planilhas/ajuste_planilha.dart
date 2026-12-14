import 'modelo_planilha.dart';

enum MotivoTreino {
  tempo('Faltou tempo'),
  esforco('Ficou pesado'),
  malEstar('Dor ou mal-estar'),
  outro('Outro motivo');

  const MotivoTreino(this.rotulo);
  final String rotulo;
}

DateTime inicioSemanaPlanilha(DateTime data) =>
    DateTime(data.year, data.month, data.day - data.weekday + 1);

String? fasePlanilha(PlanoTreino plano, int semana) {
  final total = plano.objetivo.semanas;
  if (plano.objetivo != ObjetivoPlanilha.meia &&
      plano.objetivo != ObjetivoPlanilha.maratona) {
    return null;
  }
  if (semana == total) return 'Preparação final';
  return semana <= total ~/ 3 ? 'Base' : 'Evolução';
}

int faltasRecentes(PlanoTreino plano, DateTime agora) {
  final hoje = diaPlanilha(agora);
  final inicio = DateTime(hoje.year, hoje.month, hoje.day - 7);
  return plano.treinos.where((t) {
    final data = diaPlanilha(t.data);
    return !t.iniciado && !data.isBefore(inicio) && data.isBefore(hoje);
  }).length;
}

class AjustePlanilha {
  AjustePlanilha._(this.treino, this.etapas, this._original);
  final TreinoPlanilha treino;
  final List<EtapaTreino> etapas;
  final List<EtapaTreino> _original;
  static const nome = 'Recuperação leve';

  int get segundos => etapas.fold(0, (total, e) => total + e.segundos);
  double get km => etapas.fold(0.0, (total, e) => total + e.km);

  static AjustePlanilha? para(TreinoPlanilha treino) {
    if (treino.etapas.length < 3 || treino.tipo == nome) return null;
    final blocos = treino.etapas.sublist(1, treino.etapas.length - 1);
    final tempo = blocos.fold(0, (total, e) => total + e.segundos);
    final km = blocos.fold(0.0, (total, e) => total + e.km);
    final leve = (
      nome: 'Ritmo leve ou caminhada',
      segundos: (tempo * .75).round(),
      km: km * .75,
    );
    if (leve.segundos == 0 && leve.km == 0) return null;
    return AjustePlanilha._(treino, [
      treino.etapas.first,
      leve,
      treino.etapas.last,
    ], List.of(treino.etapas));
  }

  bool podeAplicar(PlanoTreino plano, DateTime agora) =>
      !plano.encerrado &&
      plano.treinos.contains(treino) &&
      treino.estado(agora) == 'Agendado' &&
      treino.tipo != nome &&
      treino.etapas.length == _original.length &&
      treino.etapas.indexed.every((e) => e.$2 == _original[e.$1]);

  void aplicar() {
    treino.tipo = nome;
    treino.etapas
      ..clear()
      ..addAll(etapas);
  }
}

List<AjustePlanilha> proporAjustes(
  PlanoTreino plano,
  DateTime agora, {
  TreinoPlanilha? origem,
  bool retomada = false,
}) {
  if (plano.encerrado) return const [];
  if (retomada) {
    if (faltasRecentes(plano, agora) < 2) return const [];
    final recentes = plano.treinos.where((t) => t.iniciado).toList()
      ..sort((a, b) => b.data.compareTo(a.data));
    if (recentes.firstOrNull?.motivo == MotivoTreino.malEstar.name) {
      return const [];
    }
  } else if (origem == null ||
      origem.motivo == MotivoTreino.tempo.name ||
      origem.motivo == MotivoTreino.malEstar.name ||
      (origem.esforco != 'Pesado' &&
          origem.motivo != MotivoTreino.esforco.name)) {
    return const [];
  }

  final agendados =
      plano.treinos
          .where((t) => t.id != origem?.id && t.estado(agora) == 'Agendado')
          .toList()
        ..sort((a, b) => a.data.compareTo(b.data));
  final primeiro = agendados.firstOrNull;
  if (primeiro == null) return const [];
  final semana = inicioSemanaPlanilha(primeiro.data);
  final candidatos = retomada
      ? agendados.where((t) => inicioSemanaPlanilha(t.data) == semana)
      : [primeiro];
  return candidatos.take(2).map(AjustePlanilha.para).nonNulls.toList();
}
