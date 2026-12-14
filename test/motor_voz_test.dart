import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/voz/motor_voz.dart';
import 'package:flutter_tts/flutter_tts.dart';

class IosTtsRecording extends FlutterTts {
  List<IosTextToSpeechAudioCategoryOptions>? options;
  @override
  Future<dynamic> setIosAudioCategory(
    IosTextToSpeechAudioCategory category,
    List<IosTextToSpeechAudioCategoryOptions> value, [
    IosTextToSpeechAudioMode mode = IosTextToSpeechAudioMode.defaultMode,
  ]) async {
    options = value;
    return 1;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const tts = MethodChannel('flutter_tts');
  const codec = StandardMethodCodec();
  final binding = TestDefaultBinaryMessengerBinding.instance;
  final ttsCalls = <MethodCall>[], audioCalls = <String>[];
  List<Map<String, String>> voices = [];
  var focus = true;
  void callback(String method, [dynamic data]) {
    ServicesBinding.instance.channelBuffers.push(
      'flutter_tts',
      codec.encodeMethodCall(MethodCall(method, data)),
      (_) {},
    );
  }

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    ttsCalls.clear();
    audioCalls.clear();
    focus = true;
    voices = [
      {
        'name': 'pt-br-x-pte-network',
        'quality': '400',
        'locale': 'pt-BR',
        'network_required': '1',
        'features': '',
      },
      {
        'name': 'pt-br-x-ptd-unavailable',
        'quality': '500',
        'locale': 'pt-BR',
        'network_required': '0',
        'features': 'notInstalled',
      },
      {
        'name': 'pt-br-x-ptd-local',
        'quality': '400',
        'locale': 'pt_BR',
        'network_required': '0',
        'features': '',
      },
    ];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(tts, (call) async {
      ttsCalls.add(call);
      if (call.method == 'getVoices') return voices;
      if (call.method == 'speak') {
        Future.microtask(() => callback('speak.onComplete'));
      }
      if (call.method == 'stop') {
        Future.microtask(() => callback('speak.onCancel'));
      }
      return 1;
    });
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      MotorTtsNativo.audio,
      (call) async {
        audioCalls.add(call.method);
        return call.method == 'activate' ? focus : null;
      },
    );
  });
  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(tts, null);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      MotorTtsNativo.audio,
      null,
    );
    debugDefaultTargetPlatformOverride = null;
  });
  test(
    'selects installed offline pt-BR, requests transient focus and restores audio after completion',
    () async {
      final m = MotorTtsNativo();
      expect(await m.preparar(), isTrue);
      final selected =
          ttsCalls.singleWhere((c) => c.method == 'setVoice').arguments as Map;
      expect(selected['name'], 'pt-br-x-ptd-local');
      expect(selected['locale'], 'pt_BR');
      expect(
        ttsCalls.singleWhere((c) => c.method == 'setSpeechRate').arguments,
        .50,
      );
      expect(
        ttsCalls.singleWhere((c) => c.method == 'setPitch').arguments,
        1.0,
      );
      expect(
        ttsCalls.any((c) => c.method == 'setAudioAttributesForNavigation'),
        isTrue,
      );
      await m.falar('Corrida iniciada.');
      final args = ttsCalls.singleWhere((c) => c.method == 'speak').arguments;
      if (args is Map) {
        expect(args['focus'], isFalse);
      } else {
        expect(args, 'Corrida iniciada.');
      }
      expect(audioCalls, ['activate', 'deactivate']);
    },
  );
  test(
    'uses the system pt-BR default when preferred voices are missing',
    () async {
      voices = [
        {'name': 'Luciana', 'locale': 'pt-PT'},
        {'name': 'default engine voice', 'locale': 'pt-BR'},
      ];
      final m = MotorTtsNativo();
      expect(await m.preparar(), isTrue);
      expect(
        ttsCalls.singleWhere((c) => c.method == 'setLanguage').arguments,
        'pt-BR',
      );
      expect(ttsCalls.any((c) => c.method == 'setVoice'), isFalse);
      await m.falar('Fallback');
      expect(ttsCalls.any((c) => c.method == 'speak'), isTrue);
    },
  );
  test('keeps pt-BR usable when setting a preferred voice fails', () async {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(tts, (call) async {
      if (call.method == 'getVoices') return voices;
      if (call.method == 'setVoice') {
        throw PlatformException(code: 'VOICE_ERROR');
      }
      return 1;
    });
    expect(await MotorTtsNativo().preparar(), isTrue);
  });
  test(
    'refuses speech when focus is denied and still releases its session',
    () async {
      focus = false;
      final m = MotorTtsNativo();
      await m.falar('Não interromper chamada');
      expect(ttsCalls.any((c) => c.method == 'speak'), isFalse);
      expect(audioCalls, ['activate', 'deactivate']);
    },
  );
  test('speech errors release audio instead of affecting GPS', () async {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(tts, (call) async {
      if (call.method == 'getVoices') return voices;
      if (call.method == 'speak') {
        Future.microtask(() => callback('speak.onError', 'engine error'));
      }
      return 1;
    });
    final m = MotorTtsNativo();
    await m.falar('Teste');
    expect(audioCalls, ['activate', 'deactivate']);
  });
  test(
    'iOS configures ducking only when speaking, not when opening settings',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      voices = [
        {'name': 'Luciana', 'locale': 'pt-BR', 'quality': 'default'},
        {
          'name': 'Fernanda',
          'locale': 'pt_BR',
          'quality': 'premium',
          'identifier': 'fernanda-premium',
        },
        {
          'name': 'Luciana',
          'locale': 'pt-BR',
          'quality': 'enhanced',
          'identifier': 'luciana-enhanced',
        },
      ];
      final recording = IosTtsRecording();
      final m = MotorTtsNativo(tts: recording);
      expect(await m.preparar(), isTrue);
      expect(ttsCalls.any((c) => c.method == 'setIosAudioCategory'), isFalse);
      expect(audioCalls, isEmpty);
      final selected =
          ttsCalls.singleWhere((c) => c.method == 'setVoice').arguments as Map;
      expect(selected['identifier'], 'fernanda-premium');
      expect(
        ttsCalls.singleWhere((c) => c.method == 'setSpeechRate').arguments,
        .49,
      );
      await m.falar('Teste');
      expect(
        recording.options,
        unorderedEquals([
          IosTextToSpeechAudioCategoryOptions.duckOthers,
          IosTextToSpeechAudioCategoryOptions.mixWithOthers,
        ]),
      );
      expect(audioCalls, ['activate', 'deactivate']);
    },
  );
}
