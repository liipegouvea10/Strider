import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/voz/coach_voz.dart';
import 'package:strider/voz/frases_coach.dart';

class MotorFake implements MotorVoz {
  final texts = <String>[];
  bool available = true, fail = false, hold = false;
  int stops = 0;
  Completer<bool>? ready;
  Completer<void>? speaking;
  @override
  Future<bool> preparar() async => ready == null ? available : ready!.future;
  @override
  Future<void> falar(String texto) async {
    if (fail) throw StateError('TTS unavailable');
    texts.add(texto);
    if (hold) {
      speaking = Completer<void>();
      await speaking!.future;
    }
  }

  @override
  Future<void> parar() async {
    stops++;
    if (speaking?.isCompleted == false) speaking!.complete();
  }
}

Future<void> settle() async {
  for (var n = 0; n < 12; n++) {
    await Future<void>.delayed(Duration.zero);
  }
}

CoachVoz make(MotorFake m, {bool enabled = true}) => CoachVoz(
  motor: m,
  lerPreferencia: () async => enabled,
  gravarPreferencia: (_) async {},
);
void main() {
  test('announces the same kilometre in the selected app language', () async {
    for (final (idioma, inicio, marco) in [
      ('en', 'Run started.', 'Kilometer 1.'),
      ('es', 'Carrera iniciada.', 'Kilómetro 1.'),
    ]) {
      final motor = MotorFake();
      final coach = CoachVoz(
        motor: motor,
        idioma: () => idioma,
        lerPreferencia: () async => true,
      );
      final corrida = coach.novaSessao();
      corrida.atualizar(1.01, 300);
      await settle();
      expect(motor.texts.first, startsWith(inicio));
      expect(motor.texts.last, startsWith(marco));
      coach.dispose();
    }
  });

  test('Portuguese singular/plural, zero seconds and decimal distance', () {
    expect(tempoFalado(0), '0 segundos');
    expect(tempoFalado(1), '1 segundo');
    expect(tempoFalado(60), '1 minuto');
    expect(tempoFalado(61), '1 minuto e 1 segundo');
    expect(tempoFalado(122), '2 minutos e 2 segundos');
    expect(tempoFalado(3660), '61 minutos');
    expect(
      anuncioQuilometro(1, 1, 300),
      'Quilômetro 1. Distância total, 1,00 quilômetro. Ritmo médio, 5 minutos por quilômetro.',
    );
    expect(
      anuncioQuilometro(1, 1.25, 361),
      'Quilômetro 1. Distância total, 1,25 quilômetros. Ritmo médio, 4 minutos e 49 segundos por quilômetro.',
    );
  });
  test(
    'each kilometre once despite GPS oscillations and multiple crossings',
    () async {
      final m = MotorFake(), c = make(MotorFake());
      c.dispose();
      final coach = make(m);
      final run = coach.novaSessao();
      await settle();
      run.atualizar(.999, 300);
      run.atualizar(1.01, 303);
      run.atualizar(.98, 305);
      run.atualizar(1.02, 310);
      run.atualizar(3.01, 903);
      await settle();
      expect(m.texts.where((s) => s.startsWith('Quilômetro')).length, 3);
      for (var i = 1; i <= 3; i++) {
        expect(m.texts.where((s) => s.startsWith('Quilômetro $i.')).length, 1);
      }
      run.cancelar();
      await settle();
      coach.dispose();
    },
  );
  test(
    'mute persists, stops immediately and never replays skipped kilometres',
    () async {
      final m = MotorFake();
      final saved = <bool>[];
      final c = CoachVoz(
        motor: m,
        lerPreferencia: () async => true,
        gravarPreferencia: (v) async => saved.add(v),
      );
      final r = c.novaSessao();
      await settle();
      await c.definirAtiva(false);
      r.atualizar(1.1, 330);
      r.atualizar(2.1, 630);
      await settle();
      await c.definirAtiva(true);
      r.atualizar(2.3, 690);
      r.atualizar(3.1, 930);
      await settle();
      expect(saved, [false, true]);
      expect(m.texts.any((s) => s.startsWith('Quilômetro 1')), isFalse);
      expect(m.texts.any((s) => s.startsWith('Quilômetro 2')), isFalse);
      expect(m.texts.any((s) => s.startsWith('Quilômetro 3')), isTrue);
      expect(m.stops, greaterThan(1));
      c.dispose();
    },
  );
  test(
    'events do not repeat and final announcement survives screen disposal',
    () async {
      final m = MotorFake(), c = make(MotorFake());
      c.dispose();
      final coach = make(m);
      final r = coach.novaSessao();
      await settle();
      r.pausar();
      r.pausar();
      await settle();
      r.atualizar(1.1, 300);
      r.retomar();
      r.retomar();
      await settle();
      r.finalizar(1.25, 400);
      r.finalizar(1.25, 400);
      r.cancelar();
      await settle();
      expect(m.texts.where((s) => s == 'Pausando o treino.').length, 1);
      expect(m.texts.where((s) => s == 'Retomando o treino.').length, 1);
      expect(
        m.texts
            .where((s) => s == 'Treino finalizado. Excelente trabalho!')
            .length,
        1,
      );
      expect(m.texts.any((s) => s.startsWith('Quilômetro')), isFalse);
      coach.dispose();
    },
  );
  test(
    'pause interrupts active speech and clears pending milestone announcements',
    () async {
      final m = MotorFake()..hold = true;
      final c = make(m);
      final r = c.novaSessao();
      await settle();
      r.atualizar(2.1, 600);
      r.pausar();
      await settle();
      expect(m.texts, ['Corrida iniciada. Bom treino!', 'Pausando o treino.']);
      r.cancelar();
      await settle();
      c.dispose();
    },
  );
  test(
    'muting during delayed initialization never speaks after initialization',
    () async {
      final m = MotorFake()..ready = Completer<bool>();
      final c = make(m);
      c.novaSessao();
      await settle();
      await c.definirAtiva(false);
      m.ready!.complete(true);
      await settle();
      expect(m.texts, isEmpty);
      c.dispose();
    },
  );
  test(
    'missing offline voice or engine error does not stop state progression',
    () async {
      final m = MotorFake()..available = false;
      final c = make(m);
      final r = c.novaSessao();
      r.atualizar(1, 300);
      await settle();
      expect(c.disponivel, isFalse);
      expect(m.texts, isEmpty);
      expect(r.marcos.ultimo, 1);
      c.dispose();
      final failing = MotorFake()..fail = true;
      final other = make(failing);
      final active = other.novaSessao();
      active.atualizar(2, 600);
      await settle();
      active.finalizar(2, 600);
      await settle();
      expect(active.finalizada, isTrue);
      other.dispose();
    },
  );
  test(
    'an old screen cannot silence or announce over a newer workout',
    () async {
      final m = MotorFake(), c = make(MotorFake());
      c.dispose();
      final coach = make(m);
      final old = coach.novaSessao();
      await settle();
      final next = coach.novaSessao();
      await settle();
      final stops = m.stops;
      old.cancelar();
      old.atualizar(1, 300);
      old.finalizar(1, 300);
      await settle();
      expect(m.stops, stops);
      next.atualizar(1, 300);
      await settle();
      expect(m.texts.where((s) => s.startsWith('Quilômetro')).length, 1);
      coach.dispose();
    },
  );
}
