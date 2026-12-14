import 'package:uuid/uuid.dart';

enum ObjetivoPlanilha {
  cinco('Primeiros 5 km', 8),
  dez('Primeiros 10 km', 10),
  folego('Melhorar o fôlego', 6),
  rotina('Saúde e rotina ativa', 6),
  mensal('Quilometragem mensal', 4),
  meia('Meia maratona', 12),
  maratona('Maratona', 16),
  peso('Atividade para controle de peso', 6);

  const ObjetivoPlanilha(this.nome, this.semanas);
  final String nome;
  final int semanas;
}

typedef EtapaTreino = ({String nome, int segundos, double km});

class TreinoPlanilha {
  TreinoPlanilha(
    this.id,
    this.semana,
    this.data,
    this.tipo,
    this.etapas, {
    this.atividadeId,
    this.segundos,
    this.km,
    this.concluidas,
    this.esforco,
    this.motivo,
    this.pulado = false,
  });
  final String id;
  String tipo;
  final int semana;
  DateTime data;
  final List<EtapaTreino> etapas;
  String? atividadeId, esforco, motivo;
  int? segundos, concluidas;
  double? km;
  bool pulado;

  bool get iniciado => atividadeId != null;
  bool get concluido => iniciado && concluidas == etapas.length;
  int get segundosPrevistos => etapas.fold(0, (n, e) => n + e.segundos);
  double get kmPrevistos => etapas.fold(0.0, (n, e) => n + e.km);
  String estado(DateTime agora) => concluido
      ? 'Concluído'
      : iniciado
      ? 'Parcial'
      : pulado || diaPlanilha(data).isBefore(diaPlanilha(agora))
      ? 'Não realizado'
      : 'Agendado';

  Map<String, dynamic> toMap() => {
    'id': id,
    'week': semana,
    'date': data.toIso8601String(),
    'at': data.toUtc().toIso8601String(),
    'type': tipo,
    'run_id': atividadeId,
    'seconds': segundos,
    'km': km,
    'completed': concluidas,
    'effort': esforco,
    if (motivo != null) 'feedback_reason': motivo,
    'skipped': pulado,
    'steps': [
      for (final e in etapas)
        {'name': e.nome, 'seconds': e.segundos, 'km': e.km},
    ],
  };

  factory TreinoPlanilha.fromMap(Map v) => TreinoPlanilha(
    v['id'] as String,
    v['week'] as int,
    DateTime.parse(v['date'] as String),
    v['type'] as String,
    [
      for (final e in v['steps'] as List)
        (
          nome: e['name'] as String,
          segundos: e['seconds'] as int,
          km: (e['km'] as num).toDouble(),
        ),
    ],
    atividadeId: v['run_id'] as String?,
    segundos: v['seconds'] as int?,
    km: (v['km'] as num?)?.toDouble(),
    concluidas: v['completed'] as int?,
    esforco: v['effort'] as String?,
    motivo: v['feedback_reason'] as String?,
    pulado: v['skipped'] == true,
  );
}

DateTime diaPlanilha(DateTime d) => DateTime(d.year, d.month, d.day);

class PlanoTreino {
  PlanoTreino(
    this.id,
    this.objetivo,
    this.treinos, {
    this.lembretes = true,
    this.encerrado = false,
    this.dataAlvo,
    this.metaKm,
  });
  final String id;
  final ObjetivoPlanilha objetivo;
  final List<TreinoPlanilha> treinos;
  final DateTime? dataAlvo;
  final double? metaKm;
  bool lembretes, encerrado;

  TreinoPlanilha? proximo(DateTime agora) {
    if (encerrado) return null;
    final candidatos =
        treinos.where((t) => t.estado(agora) == 'Agendado').toList()
          ..sort((a, b) => a.data.compareTo(b.data));
    return candidatos.firstOrNull;
  }

  bool podeReagendar(TreinoPlanilha treino, DateTime dia) {
    if (encerrado ||
        treino.iniciado ||
        treino.pulado ||
        diaPlanilha(dia).isBefore(diaPlanilha(DateTime.now()))) {
      return false;
    }
    final segunda = diaPlanilha(
      treino.data,
    ).subtract(Duration(days: treino.data.weekday - 1));
    final alvo = diaPlanilha(dia);
    final limite = DateTime(segunda.year, segunda.month, segunda.day + 7);
    if (alvo.isBefore(segunda) || !alvo.isBefore(limite)) return false;
    return !treinos.any((t) {
      if (t.id == treino.id || t.pulado) return false;
      final delta = (DateTime.utc(
        t.data.year,
        t.data.month,
        t.data.day,
      ).difference(DateTime.utc(alvo.year, alvo.month, alvo.day))).inDays.abs();
      return delta == 0 ||
          (delta == 1 && (t.tipo == 'Longão' || treino.tipo == 'Longão'));
    });
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'goal': objetivo.name,
    'reminders': lembretes,
    'target_date': dataAlvo?.toIso8601String(),
    'target_km': metaKm,
    'archived': encerrado,
    'sessions': treinos.map((t) => t.toMap()).toList(),
  };

  factory PlanoTreino.fromMap(Map m) => PlanoTreino(
    m['id'] as String,
    ObjetivoPlanilha.values.byName(m['goal'] as String),
    [for (final t in m['sessions'] as List) TreinoPlanilha.fromMap(t as Map)],
    lembretes: m['reminders'] == true,
    encerrado: m['archived'] == true,
    dataAlvo: DateTime.tryParse(m['target_date'] as String? ?? ''),
    metaKm: (m['target_km'] as num?)?.toDouble(),
  );
}

PlanoTreino montarPlanilha({
  required String id,
  required ObjetivoPlanilha objetivo,
  required Set<int> dias,
  required DateTime inicio,
  required int hora,
  required int minuto,
  required double kmSemana,
  required int minutosConfortaveis,
  double? metaMensal,
  DateTime? prova,
}) {
  final ordenados = dias.toList()..sort();
  if (ordenados.length < 2 ||
      ordenados.length > 3 ||
      ordenados.any((d) => d < 1 || d > 7)) {
    throw const FormatException('Escolha dois ou três dias da semana.');
  }
  final evento =
      objetivo == ObjetivoPlanilha.meia ||
      objetivo == ObjetivoPlanilha.maratona;
  final base = objetivo == ObjetivoPlanilha.maratona ? 30 : 18;
  if (evento && kmSemana < base) {
    throw const FormatException(
      'Escolha uma planilha de base primeiro. O histórico recente é insuficiente para este modelo de prova.',
    );
  }
  if (evento && ordenados.length < 3) {
    throw const FormatException('Escolha três dias para este modelo de prova.');
  }
  final segunda = DateTime(
    inicio.year,
    inicio.month,
    inicio.day - inicio.weekday + 1,
  );
  final aindaHaTreinos = ordenados.any(
    (d) => DateTime(
      segunda.year,
      segunda.month,
      segunda.day + d - 1,
      hora,
      minuto,
    ).isAfter(inicio),
  );
  final primeira =
      evento || objetivo == ObjetivoPlanilha.mensal || !aindaHaTreinos
      ? DateTime(segunda.year, segunda.month, segunda.day + 7)
      : segunda;
  if (prova != null &&
      diaPlanilha(prova).isBefore(
        DateTime(
          primeira.year,
          primeira.month,
          primeira.day + objetivo.semanas * 7,
        ),
      )) {
    throw const FormatException(
      'A data é curta para este modelo. Escolha uma data posterior ou um plano de base.',
    );
  }
  if (objetivo == ObjetivoPlanilha.mensal &&
      (!((metaMensal ?? 0).isFinite) ||
          (metaMensal ?? 0) <= 0 ||
          metaMensal! > (kmSemana * 4.4).clamp(12, 320))) {
    throw const FormatException(
      'Revise a meta mensal de acordo com o histórico recente.',
    );
  }
  final treinos = <TreinoPlanilha>[];
  for (var semana = 1; semana <= objetivo.semanas; semana++) {
    for (final (indice, dia) in ordenados.indexed) {
      final data = DateTime(
        primeira.year,
        primeira.month,
        primeira.day + (semana - 1) * 7 + dia - 1,
        hora,
        minuto,
      );
      if (!data.isAfter(inicio)) continue;
      final longao =
          indice == ordenados.length - 1 &&
          (evento ||
              objetivo == ObjetivoPlanilha.dez ||
              objetivo == ObjetivoPlanilha.mensal);
      final ritmo =
          indice == 1 &&
          !longao &&
          semana >= 3 &&
          minutosConfortaveis >= 25 &&
          (evento ||
              objetivo == ObjetivoPlanilha.folego ||
              objetivo == ObjetivoPlanilha.dez);
      final inicioLeve = minutosConfortaveis < 15;
      final curta = semana % 4 == 0 || (evento && semana == objetivo.semanas);
      var minutos =
          (minutosConfortaveis.clamp(evento ? 30 : 10, evento ? 55 : 40) +
          (semana - 1) * (evento ? 3 : 2));
      if (longao) minutos = (minutos * (evento ? 1.45 : 1.2)).round();
      if (curta) minutos = (minutos * .8).round();
      final etapas = <EtapaTreino>[(nome: 'Aquecimento', segundos: 300, km: 0)];
      if (ritmo) {
        for (var bloco = 0; bloco < 4; bloco++) {
          etapas.add((nome: 'Aceleração controlada', segundos: 60, km: 0));
          etapas.add((nome: 'Recuperação leve', segundos: 120, km: 0));
        }
      } else if (objetivo == ObjetivoPlanilha.mensal) {
        etapas.add((
          nome: 'Ritmo leve',
          segundos: 0,
          km: metaMensal! / (4 * ordenados.length),
        ));
      } else if (inicioLeve) {
        for (var bloco = 0; bloco < (minutos ~/ 3).clamp(4, 10); bloco++) {
          etapas.add((nome: 'Corrida leve', segundos: 60, km: 0));
          etapas.add((nome: 'Caminhada', segundos: 120, km: 0));
        }
      } else {
        etapas.add((
          nome: 'Corrida em ritmo leve',
          segundos: minutos * 60,
          km: 0,
        ));
      }
      etapas.add((nome: 'Volta à calma', segundos: 300, km: 0));
      treinos.add(
        TreinoPlanilha(
          const Uuid().v5(id, '$semana-$dia'),
          semana,
          data,
          longao
              ? 'Longão'
              : ritmo
              ? (evento ? 'Intervalado' : 'Fartlek')
              : inicioLeve
              ? 'Corrida e caminhada'
              : curta
              ? 'Recuperação'
              : 'Corrida leve',
          etapas,
        ),
      );
    }
  }
  return PlanoTreino(
    id,
    objetivo,
    treinos,
    dataAlvo: prova,
    metaKm: objetivo == ObjetivoPlanilha.mensal ? metaMensal : null,
  );
}

class AcompanhamentoPlanilha {
  AcompanhamentoPlanilha(this.treino);
  final TreinoPlanilha treino;
  int concluidas = 0, _inicioSeg = 0;
  double _inicioKm = 0;

  Map<String, dynamic> checkpoint() => {
    'treino': treino.toMap(),
    'concluidas': concluidas,
    'segundos': _inicioSeg,
    'km': _inicioKm,
  };

  factory AcompanhamentoPlanilha.restaurar(Map dados) {
    final guia = AcompanhamentoPlanilha(
      TreinoPlanilha.fromMap(dados['treino'] as Map),
    );
    return guia
      ..concluidas = (dados['concluidas'] as int).clamp(
        0,
        guia.treino.etapas.length,
      )
      .._inicioSeg = dados['segundos'] as int
      .._inicioKm = (dados['km'] as num).toDouble();
  }

  EtapaTreino? get etapa =>
      concluidas < treino.etapas.length ? treino.etapas[concluidas] : null;
  ({int segundos, double km}) falta(int segundos, double km) {
    final atual = etapa;
    return atual == null
        ? (segundos: 0, km: 0.0)
        : (
            segundos: (atual.segundos - (segundos - _inicioSeg)).clamp(
              0,
              atual.segundos,
            ),
            km: (atual.km - (km - _inicioKm)).clamp(0, atual.km).toDouble(),
          );
  }

  bool atualizar(int segundos, double km) {
    final atual = etapa;
    if (atual == null) return false;
    final restante = falta(segundos, km);
    if (restante.segundos > 0 || restante.km > 0.00001) return false;
    concluidas++;
    _inicioSeg = segundos;
    _inicioKm = km;
    return true;
  }
}
