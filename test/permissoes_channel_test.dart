import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/servico_permissoes_corrida.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('strider/location_permissions');
  final calls = <String>[];
  setUp(() {
    calls.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          if (call.method == 'trackingStatus') {
            return {'notifications': false, 'batteryExempt': false};
          }
          if (call.method == 'openBatterySettings') return 'app';
          return null;
        });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  test(
    'atalhos e estados são independentes; abrir não equivale a conceder',
    () async {
      final service = PermissoesCorrida();
      expect(await service.abrirBateria(), 'app');
      expect(await service.bateriaSemOtimizacao(), false);
      await service.solicitarNotificacoes();
      await service.abrirNotificacoes();
      expect(await service.notificacoesAtivas(), false);
      expect(
        calls,
        containsAll([
          'openBatterySettings',
          'trackingStatus',
          'requestNotifications',
          'openNotificationSettings',
        ]),
      );
      expect(calls, isNot(contains('requestBackground')));
    },
  );
  test('iOS não chama atalhos Android nem pede Always', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final service = PermissoesCorrida();
    await service.solicitarSegundoPlano();
    await service.abrirNotificacoes();
    expect(await service.abrirBateria(), 'unsupported');
    expect(await service.notificacoesAtivas(), null);
    expect(await service.bateriaSemOtimizacao(), null);
    expect(calls, isEmpty);
  });
  test(
    'falha nativa retorna estado desconhecido em vez de autorização',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (call) async => throw PlatformException(code: 'unavailable'),
          );
      expect(await PermissoesCorrida().bateriaSemOtimizacao(), isNull);
      expect(await PermissoesCorrida().notificacoesAtivas(), isNull);
    },
  );
}
