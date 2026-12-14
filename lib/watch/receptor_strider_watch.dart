import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../servico_armazenamento.dart';

/// Native inbox is durable even without a running Dart isolate. No watch token is stored.
class ReceptorStriderWatch {
  ReceptorStriderWatch._();
  static final instance = ReceptorStriderWatch._();
  static const channel = MethodChannel('strider/watch');
  static final sincronizada = ValueNotifier<Map<String, String>?>(null);
  bool _started = false, _busy = false;
  final _notified = <String>{};
  void iniciar() {
    if (_started) return;
    _started = true;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'pending') await processar();
    });
    unawaited(processar());
  }

  Future<void> processar() async {
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform)) {
      return;
    }
    final client = Supabase.instance.client;
    final owner = client.auth.currentUser?.id;
    try {
      await channel.invokeMethod<void>('account', {'owner': owner ?? ''});
    } catch (_) {
      return;
    }
    if (_busy) return;
    _busy = true;
    try {
      if (owner == null) return;
      final pending =
          await channel.invokeListMethod<dynamic>('pending', {
            'owner': owner,
          }) ??
          [];
      for (final row in pending) {
        if (client.auth.currentUser?.id != owner) return;
        try {
          final envelope = Map<String, dynamic>.from(
            jsonDecode((row as Map)['envelope'] as String) as Map,
          );
          final identity = identidadeEnvelope(envelope);
          if (identity['owner'] != owner) continue;
          final response = await client.functions.invoke(
            'strider-watch',
            body: envelope,
          );
          if (client.auth.currentUser?.id != owner) return;
          final result = Map<String, dynamic>.from(response.data as Map);
          if (response.status != 200 ||
              result['status'] != 'imported' ||
              result['run_id'] != identity['run_id']) {
            continue;
          }
          await ServicoArmazenamento.sincronizar();
          if (client.auth.currentUser?.id != owner) return;
          var loaded = (await ServicoArmazenamento.carregarCorridas()).any(
            (r) => r['id'] == result['run_id'],
          );
          if (!loaded) {
            await ServicoArmazenamento.sincronizar();
            loaded = (await ServicoArmazenamento.carregarCorridas()).any(
              (r) => r['id'] == result['run_id'],
            );
          }
          if (client.auth.currentUser?.id != owner) return;
          await channel.invokeMethod<void>('ack', {
            'owner': owner,
            'run_id': result['run_id'],
            'digest': result['digest'],
          });
          final key = '$owner:${result['run_id']}';
          if (loaded && _notified.add(key)) {
            sincronizada.value = {
              'owner': owner,
              'run_id': result['run_id'] as String,
            };
          }
        } catch (_) {
          /* Native and watch queues retain rejected/offline transfers; never credit optimistically. */
        }
      }
    } on MissingPluginException {
      // Platforms without a companion keep their existing startup and auth flow.
    } catch (_) {
      /* Retried on next lifecycle/auth/periodic sync. */
    } finally {
      _busy = false;
    }
  }
}

Map<String, String> identidadeEnvelope(Map<String, dynamic> envelope) {
  final encoded = envelope['payload'];
  if (encoded is! String || encoded.length > 6000000) {
    throw const FormatException('Invalid watch payload');
  }
  final data = jsonDecode(utf8.decode(base64Decode(encoded))) as Map;
  final pattern = RegExp(
    r'^[a-fA-F0-9]{8}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{12}$',
  );
  if (data['version'] != 1 ||
      data['owner'] is! String ||
      data['run_id'] is! String ||
      !pattern.hasMatch(data['owner']) ||
      !pattern.hasMatch(data['run_id'])) {
    throw const FormatException('Invalid watch identity');
  }
  return {'owner': data['owner'], 'run_id': data['run_id']};
}
