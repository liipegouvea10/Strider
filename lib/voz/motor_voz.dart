import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'contrato_motor_voz.dart';

/// Usa as vozes disponibilizadas pelo sintetizador do sistema.
class MotorTtsNativo implements MotorVoz {
  static const audio = MethodChannel('strider/coach_audio');
  MotorTtsNativo({FlutterTts? tts, String Function()? idioma})
    : _tts = tts ?? FlutterTts(),
      _idioma = idioma ?? _portugues;
  static String _portugues() => 'pt-BR';
  final FlutterTts _tts;
  final String Function() _idioma;
  Completer<void>? _terminou;
  int _token = 0;
  String? _idiomaPronto;
  void Function()? aoInterromper;
  Future<bool>? _preparo;
  void _concluir() {
    final c = _terminou;
    if (c != null && !c.isCompleted) c.complete();
  }

  @override
  Future<bool> preparar() {
    final idioma = _idioma();
    if (_preparo case final preparo?) {
      return preparo.then((_) => preparar());
    }
    if (_idiomaPronto == idioma) return Future.value(true);
    _idiomaPronto = null;
    return _preparo = _configurar(idioma)
        .timeout(const Duration(seconds: 10), onTimeout: () => false)
        .whenComplete(() => _preparo = null);
  }

  Future<bool> _configurar(String idioma) async {
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform)) {
      return false;
    }
    try {
      _tts.setCompletionHandler(_concluir);
      _tts.setCancelHandler(_concluir);
      _tts.setErrorHandler((_) => _concluir());
      audio.setMethodCallHandler((call) async {
        if (call.method == 'interrupted') {
          aoInterromper?.call();
          await parar();
        }
      });
      await _tts.awaitSpeakCompletion(false);
      final android = defaultTargetPlatform == TargetPlatform.android;
      final idiomaPronto = await _tts.setLanguage(idioma) == 1;
      final vozPreferida = idioma == 'pt-BR' && await _selecionarVoz(android);
      if (!vozPreferida && !idiomaPronto) return false;
      await _tts.setSpeechRate(android ? .50 : .49);
      await _tts.setPitch(1);
      await _tts.setVolume(1);
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _tts.setAudioAttributesForNavigation();
      } else {
        await _tts.autoStopSharedSession(true);
      }
      _idiomaPronto = idioma;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _selecionarVoz(bool android) async {
    final dynamic voices;
    try {
      voices = await _tts.getVoices;
    } catch (_) {
      return false; // Mantém o idioma padrão se o motor não listar as vozes.
    }
    if (voices is! List) return false;

    final favoritas = android
        ? const ['pt-br-x-ptd', 'pt-br-x-pte']
        : const ['luciana', 'fernanda'];
    final candidatas = <(int, bool, Map<String, String>)>[];
    for (final v in voices.whereType<Map>()) {
      final name = v['name'], locale = v['locale'];
      if (name is! String || locale is! String) continue;
      if (locale.trim().replaceAll('_', '-').toLowerCase() != 'pt-br') {
        continue;
      }
      final nome = name.toLowerCase();
      if (!favoritas.any(nome.contains)) continue;
      if (android &&
          '${v['features']}'.toLowerCase().contains('notinstalled')) {
        continue;
      }
      final identifier = v['identifier'];
      final quality = '${v['quality']}'.toLowerCase();
      final score = switch (quality) {
        'premium' => 3,
        'enhanced' => 2,
        _ => int.tryParse(quality) ?? 0,
      };
      final network =
          '${v['network_required']}' == '1' ||
          v['network_required'] == true ||
          v['network_required'] == 'true' ||
          nome.contains('-network');
      candidatas.add((
        score,
        network,
        {
          'name': name,
          'locale': locale,
          if (identifier is String) 'identifier': identifier,
        },
      ));
    }
    candidatas.sort((a, b) {
      final qualityOrder = b.$1.compareTo(a.$1);
      if (qualityOrder != 0) return qualityOrder;
      if (a.$2 != b.$2) return a.$2 ? 1 : -1;
      return a.$3['name']!.compareTo(b.$3['name']!);
    });
    for (final (_, _, voice) in candidatas) {
      try {
        if (await _tts.setVoice(voice) == 1) return true;
      } catch (_) {
        // Uma voz pode desaparecer ou falhar ao carregar. Tenta a próxima.
      }
    }
    return false;
  }

  @override
  Future<void> falar(String texto) async {
    final token = _token;
    if (!await preparar() || token != _token) return;
    final done = Completer<void>();
    _terminou = done;
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
          IosTextToSpeechAudioCategoryOptions.duckOthers,
          IosTextToSpeechAudioCategoryOptions.mixWithOthers,
        ], IosTextToSpeechAudioMode.voicePrompt);
      }
      if (await audio
                  .invokeMethod<bool>('activate')
                  .timeout(const Duration(seconds: 4)) !=
              true ||
          token != _token) {
        return;
      }
      // Native channel owns focus so error/cancel/timeout always release it.
      final result = await _tts
          .speak(texto, focus: false)
          .timeout(const Duration(seconds: 4));
      if (result != 1) _concluir();
      await done.future.timeout(const Duration(seconds: 40));
    } finally {
      if (!done.isCompleted) {
        try {
          await _tts.stop().timeout(const Duration(seconds: 2));
          await done.future.timeout(const Duration(seconds: 1));
        } catch (_) {}
      }
      if (identical(_terminou, done)) _terminou = null;
      try {
        await audio.invokeMethod<void>('deactivate');
      } catch (_) {}
    }
  }

  @override
  Future<void> parar() async {
    _token++;
    final current = _terminou;
    try {
      await _tts.stop().timeout(const Duration(seconds: 2));
      if (current != null) {
        await current.future.timeout(const Duration(seconds: 1));
      }
    } catch (_) {
    } finally {
      if (current != null && !current.isCompleted) current.complete();
      try {
        await audio.invokeMethod<void>('deactivate');
      } catch (_) {}
    }
  }
}
