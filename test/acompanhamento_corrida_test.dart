import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strider/acompanhamento_corrida.dart';
import 'package:strider/convites_strider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  setUp(() async {
    await AcompanhamentoCorrida.encerrar();
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AcompanhamentoCorrida.channel, (call) async {
          calls.add(call);
          return null;
        });
  });
  tearDown(() async {
    await AcompanhamentoCorrida.encerrar();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AcompanhamentoCorrida.channel, null);
  });
  test(
    'início, pausa, retomada e fim carregam métricas reais sem duplicar pace',
    () async {
      AcompanhamentoCorrida.iniciar('run-a');
      await AcompanhamentoCorrida.atualizar(
        segundos: 1095,
        km: 3.42,
        inicio: true,
      );
      await AcompanhamentoCorrida.atualizar(
        segundos: 1096,
        km: 3.43,
        pausada: true,
      );
      await AcompanhamentoCorrida.atualizar(segundos: 1096, km: 3.43);
      await AcompanhamentoCorrida.encerrar();
      expect(calls.map((c) => c.method), [
        'updateRun',
        'updateRun',
        'updateRun',
        'endRun',
      ]);
      expect(calls.first.arguments['seconds'], 1095);
      expect(calls.first.arguments['distanceKm'], 3.42);
      expect(calls.first.arguments['pace'], '5:20');
      expect(calls[1].arguments['pace'], '5:20');
      expect(calls[1].arguments['paused'], true);
      expect(calls[2].arguments['paused'], false);
      expect(calls.last.arguments['runId'], 'run-a');
      await AcompanhamentoCorrida.atualizar(segundos: 1100, km: 4);
      expect(calls.length, 4);
    },
  );
  test(
    'updates aguardando são descartados ao finalizar, sem recriar atividade',
    () async {
      final started = Completer<void>(), gate = Completer<void>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(AcompanhamentoCorrida.channel, (c) async {
            calls.add(c);
            if (c.method == 'updateRun') {
              started.complete();
              await gate.future;
            }
            return null;
          });
      AcompanhamentoCorrida.iniciar('old');
      final initial = AcompanhamentoCorrida.atualizar(
        segundos: 0,
        km: 0,
        inicio: true,
      );
      await started.future;
      expect(calls.single.arguments['pace'], isNull);
      final paused = AcompanhamentoCorrida.atualizar(
        segundos: 2,
        km: .01,
        pausada: true,
      );
      final end = AcompanhamentoCorrida.encerrar();
      gate.complete();
      await Future.wait([initial, paused, end]);
      expect(calls.map((c) => c.method), ['updateRun', 'endRun']);
    },
  );
  test(
    'Live Activity link só retorna a sessão existente; convite continua intacto',
    () async {
      final before = AcompanhamentoCorrida.retorno.value;
      ConvitesStrider.receber(Uri.parse('strider://run'));
      expect(AcompanhamentoCorrida.retorno.value, before);
      AcompanhamentoCorrida.iniciar('live');
      ConvitesStrider.receber(Uri.parse('strider://run'));
      expect(AcompanhamentoCorrida.retorno.value, before + 1);
      expect(
        ConvitesStrider.interpretar(
          'strider://duel/11111111-1111-4111-8111-111111111111',
        ),
        isNotNull,
      );
    },
  );
  test('falha de apresentação não impede encerrar a sessão', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          AcompanhamentoCorrida.channel,
          (c) async => throw PlatformException(code: 'unavailable'),
        );
    AcompanhamentoCorrida.iniciar('no-display');
    await AcompanhamentoCorrida.atualizar(segundos: 0, km: 0, inicio: true);
    await AcompanhamentoCorrida.encerrar();
  });
}
