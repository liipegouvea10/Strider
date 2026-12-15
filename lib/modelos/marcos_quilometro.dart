/// Watermarks, rather than a growing list: no limit on the run's milestones.
/// This state never controls recording, distance calculation or the stopwatch.
class MarcosQuilometro {
  MarcosQuilometro({int recuperado = 0})
    : atingido = recuperado < 0 ? 0 : recuperado,
      apresentado = recuperado < 0 ? 0 : recuperado;

  int atingido;
  int apresentado;

  void observar(double km) {
    if (!km.isFinite || km < 0) return;
    final completo = km.floor();
    if (completo > atingido) atingido = completo;
  }

  int? retirar() => apresentado < atingido ? ++apresentado : null;

  void descartarPendentes() => apresentado = atingido;

  /// On returning from the lock screen, show only the latest new milestone.
  /// Never replay the whole backlog over the runner's live controls.
  void manterApenasUltimo() {
    if (atingido > apresentado + 1) apresentado = atingido - 1;
  }
}

bool marcoQuilometroEspecial(int km) => km > 0 && km % 5 == 0;

/// Portuguese keys are translated using the app's existing localization system.
({String titulo, String apoio}) incentivoQuilometro(int km) {
  if (marcoQuilometroEspecial(km)) {
    const especiais = [
      (
        titulo: 'MAIS LONGE.\nMAIS CONFIANÇA.',
        apoio: 'Mais uma conquista no seu caminho.',
      ),
      (
        titulo: 'SUA DEDICAÇÃO\nVIRA DISTÂNCIA.',
        apoio: 'Celebre cada quilômetro dessa jornada.',
      ),
      (
        titulo: 'OLHA O CAMINHO\nQUE VOCÊ FEZ.',
        apoio: 'Seu esforço merece ser celebrado.',
      ),
    ];
    return especiais[((km ~/ 5) - 1) % especiais.length];
  }
  const normais = [
    (
      titulo: 'CADA PASSO,\nUMA CONQUISTA.',
      apoio: 'Siga no seu ritmo.\nVocê está avançando.',
    ),
    (
      titulo: 'VOCÊ ESTÁ\nCONSTRUINDO RITMO.',
      apoio: 'Mais um quilômetro para se orgulhar.',
    ),
    (
      titulo: 'SEU ESFORÇO\nESTÁ FAZENDO HISTÓRIA.',
      apoio: 'Cada passo faz parte da sua evolução.',
    ),
    (
      titulo: 'NO SEU RITMO.\nNO SEU CAMINHO.',
      apoio: 'Você está fazendo acontecer.',
    ),
    (
      titulo: 'MAIS UM KM.\nMAIS UMA CONQUISTA.',
      apoio: 'Valorize o caminho que você já percorreu.',
    ),
    (
      titulo: 'UM PASSO\nDE CADA VEZ.',
      apoio: 'A sua dedicação faz a diferença.',
    ),
  ];
  return normais[((km > 0 ? km : 1) - 1) % normais.length];
}
