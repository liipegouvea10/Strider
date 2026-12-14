import 'contrato_motor_voz.dart';
export 'contrato_motor_voz.dart';
import 'dart:async';
import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'motor_voz.dart';
import 'frases_coach.dart';
import '../ui/idioma_strider.dart';

class CoachVoz extends ChangeNotifier {
  CoachVoz({
    required this.motor,
    Future<bool> Function()? lerPreferencia,
    Future<void> Function(bool)? gravarPreferencia,
    String Function()? idioma,
  }) : _idioma = idioma ?? _portugues,
       _ler =
           lerPreferencia ??
           (() async =>
               (await SharedPreferences.getInstance()).getBool(
                 'strider_coach_voz',
               ) ??
               true),
       _gravar =
           gravarPreferencia ??
           ((v) async {
             await (await SharedPreferences.getInstance()).setBool(
               'strider_coach_voz',
               v,
             );
           }) {
    final backend = motor;
    if (backend is MotorTtsNativo) backend.aoInterromper = _interromper;
  }
  static String _portugues() => 'pt';
  static String _idiomaApp() => IdiomaStrider.localeEfetivo.languageCode;
  static final instance = CoachVoz(
    idioma: _idiomaApp,
    motor: MotorTtsNativo(
      idioma: () => switch (_idiomaApp()) {
        'en' => 'en-US',
        'es' => 'es-ES',
        _ => 'pt-BR',
      },
    ),
  );
  final MotorVoz motor;
  final String Function() _idioma;
  String? _idiomaPreparado;
  final Future<bool> Function() _ler;
  final Future<void> Function(bool) _gravar;
  bool ativa = true, disponivel = false, carregada = false;
  Future<void>? _preparo;
  Future<void> _barreira = Future.value();
  final _fila = Queue<(int, String)>();
  int _geracao = 0, _preferencia = 0, _sessao = 0;
  Future<void> _persistencia = Future.value();
  bool _processando = false;
  Future<void> preparar({bool verificar = false}) {
    final idioma = _idioma();
    if (carregada && (verificar || _idiomaPreparado != idioma)) {
      _preparo = null;
    }
    if (_preparo == null) _idiomaPreparado = idioma;
    return _preparo ??= _inicializar();
  }

  Future<void> _inicializar() async {
    final preferenceVersion = _preferencia;
    try {
      final saved = await _ler();
      if (_preferencia == preferenceVersion) ativa = saved;
      disponivel = await motor.preparar();
    } catch (_) {
      disponivel = false;
    }
    carregada = true;
    notifyListeners();
  }

  Future<void> definirAtiva(bool value) async {
    _preferencia++;
    ativa = value;
    notifyListeners();
    if (!value) _interromper();
    try {
      _persistencia = _persistencia
          .then((_) => _gravar(value))
          .catchError((Object _) {});
      await _persistencia;
    } catch (_) {
      /* Storage cannot block the workout. */
    }
    if (value) await preparar(verificar: true);
  }

  void _interromper() {
    _geracao++;
    _fila.clear();
    _barreira = _barreira.then((_) => motor.parar()).catchError((Object _) {});
  }

  void _anunciar(String text, {bool prioridade = false}) {
    if (prioridade) _interromper();
    if (!ativa) return;
    _fila.add((_geracao, text));
    unawaited(_processar());
  }

  Future<void> _processar() async {
    if (_processando) return;
    _processando = true;
    try {
      await preparar();
      while (_fila.isNotEmpty) {
        final (generation, text) = _fila.removeFirst();
        await _barreira;
        if (!ativa || !disponivel || generation != _geracao) continue;
        try {
          await motor.falar(text);
        } catch (_) {
          /* TTS failure never pauses GPS. */
        }
      }
    } finally {
      _processando = false;
    }
  }

  SessaoCoach novaSessao({int? ultimoKmRecuperado}) {
    _interromper();
    final sessao = SessaoCoach._(this, ++_sessao);
    if (ultimoKmRecuperado == null) {
      sessao._iniciar();
    } else {
      sessao.pausada = true;
      sessao.marcos.ultimo = ultimoKmRecuperado;
    }
    return sessao;
  }
}

class SessaoCoach {
  SessaoCoach._(this.coach, this._id);
  final int _id;
  bool get _atual => _id == coach._sessao;
  final CoachVoz coach;
  final marcos = MarcosCoach();
  bool pausada = false, finalizada = false, cancelada = false;
  String _frase(String pt, String en, String es) => switch (coach._idioma()) {
    'en' => en,
    'es' => es,
    _ => pt,
  };

  void _iniciar() => coach._anunciar(
    _frase(
      'Corrida iniciada. Bom treino!',
      'Run started. Have a great workout!',
      'Carrera iniciada. ¡Buen entrenamiento!',
    ),
  );
  void atualizar(double km, int segundos) {
    if (!_atual || pausada || finalizada || cancelada || segundos < 0) return;
    for (final n in marcos.atualizar(km)) {
      coach._anunciar(
        anuncioQuilometro(n, km, segundos, idioma: coach._idioma()),
      );
    }
  }

  void anunciarEtapa(String texto) {
    if (_atual && !pausada && !finalizada && !cancelada) {
      coach._anunciar(texto);
    }
  }

  void pausar() {
    if (!_atual || pausada || finalizada || cancelada) return;
    pausada = true;
    coach._anunciar(
      _frase(
        'Pausando o treino.',
        'Workout paused.',
        'Entrenamiento en pausa.',
      ),
      prioridade: true,
    );
  }

  void retomar() {
    if (!_atual || !pausada || finalizada || cancelada) return;
    pausada = false;
    coach._anunciar(
      _frase(
        'Retomando o treino.',
        'Resuming your workout.',
        'Reanudando el entrenamiento.',
      ),
      prioridade: true,
    );
  }

  void finalizar(double km, int segundos) {
    if (!_atual || finalizada || cancelada) return;
    finalizada = true;
    if (km.isFinite && km >= 0 && segundos >= 0) {
      coach._anunciar(
        _frase(
          'Treino finalizado. Excelente trabalho!',
          'Workout complete. Great job!',
          'Entrenamiento finalizado. ¡Excelente trabajo!',
        ),
        prioridade: true,
      );
    }
  }

  void cancelar() {
    if (!_atual || finalizada || cancelada) return;
    cancelada = true;
    coach._interromper();
  }
}
