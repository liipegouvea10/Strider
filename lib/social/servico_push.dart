import 'dart:async';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../convites_strider.dart';
import '../servico_permissoes_corrida.dart';

@pragma('vm:entry-point')
Future<void> striderPushBackground(RemoteMessage message) async {
  if (ServicoPush.configurado && Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: ServicoPush.opcoes);
  }
  // Mensagens com notification são exibidas pelo próprio FCM/APNs.
}

enum ResultadoPush { sucesso, permissaoNegada, falha }

enum EstadoNotificacoes {
  semConfiguracao,
  bloqueadas,
  desativadas,
  ativas,
  falha,
}

abstract final class ServicoPush {
  static const _preferencia = 'strider_push_ativado';
  static Future<void> _fila = Future.value();

  static Future<T> _serializar<T>(Future<T> Function() acao) {
    final atual = _fila.then((_) => acao());
    _fila = atual.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return atual;
  }

  static Future<bool> _habilitadoNoApp() async =>
      (await SharedPreferences.getInstance()).getBool(_preferencia) ?? true;

  static Future<AuthorizationStatus> _autorizacao() async =>
      (await FirebaseMessaging.instance.getNotificationSettings())
          .authorizationStatus;

  static Future<bool> _permitidoNoSistema() async {
    final status = await _autorizacao();
    if (status != AuthorizationStatus.authorized &&
        status != AuthorizationStatus.provisional) {
      return false;
    }
    return ios || await _channel.invokeMethod<bool>('enabled') == true;
  }

  static Future<void> _apresentarNoIos(bool enabled) async {
    if (!ios) return;
    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
          alert: enabled,
          badge: enabled,
          sound: enabled,
        );
  }

  static Future<void> notificarAtividadeSalva({
    required String id,
    required String titulo,
    required String corpo,
  }) async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    try {
      if (!await _habilitadoNoApp()) return;
      await _channel.invokeMethod<void>('workoutSaved', {
        'id': id,
        'title': titulo,
        'body': corpo,
      });
    } catch (_) {
      // A notificação não interfere no salvamento da atividade.
    }
  }

  static Future<void> abrirConfiguracoes() {
    final permissoes = PermissoesCorrida();
    return ios
        ? permissoes.abrirConfiguracoes()
        : permissoes.abrirNotificacoes();
  }

  static const _channel = MethodChannel('strider/social_push');
  static const _project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _sender = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static bool get ios => !kIsWeb && Platform.isIOS;
  static String get _api => ios
      ? const String.fromEnvironment('FIREBASE_IOS_API_KEY')
      : const String.fromEnvironment('FIREBASE_ANDROID_API_KEY');
  static String get _app => ios
      ? const String.fromEnvironment('FIREBASE_IOS_APP_ID')
      : const String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  static bool get configurado =>
      !kIsWeb &&
      (Platform.isAndroid || Platform.isIOS) &&
      [_project, _sender, _api, _app].every((v) => v.isNotEmpty);
  static FirebaseOptions get opcoes => FirebaseOptions(
    apiKey: _api,
    appId: _app,
    messagingSenderId: _sender,
    projectId: _project,
    iosBundleId: ios
        ? const String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID')
        : null,
  );
  static Future<void>? _iniciando;
  static bool _pronto = false;
  static bool _ouvindo = false;
  static String? _token, _dono;
  static Future<void> iniciar() => _iniciando ??= _iniciar();
  static Future<void> _iniciar() async {
    if (!configurado) return;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: opcoes);
      FirebaseMessaging.onBackgroundMessage(striderPushBackground);
      await _apresentarNoIos(await _habilitadoNoApp());
      if (!_ouvindo) {
        FirebaseMessaging.onMessageOpenedApp.listen(_abrir);
        FirebaseMessaging.onMessage.listen((m) async {
          if (!await _habilitadoNoApp() ||
              Supabase.instance.client.auth.currentUser == null ||
              m.data['recipient'] !=
                  Supabase.instance.client.auth.currentUser?.id) {
            return;
          }
          if (!ios) {
            unawaited(
              _channel
                  .invokeMethod('show', {
                    'title':
                        m.notification?.title ?? 'Novo Desafio no Strider!',
                    'body': m.notification?.body ?? '',
                    'duel': m.data['duel_id'],
                    'post': m.data['post_id'],
                    'training': m.data['session_id'],
                  })
                  .catchError((_) {}),
            );
          }
        });
        FirebaseMessaging.instance.onTokenRefresh.listen(
          (token) => unawaited(
            _serializar(() async {
              if (await _habilitadoNoApp() && await _permitidoNoSistema()) {
                await _registrar(token);
              }
            }).catchError((_) {}),
          ),
        );
        Supabase.instance.client.auth.onAuthStateChange.listen((event) {
          if (event.session == null) {
            unawaited(desativar());
          } else {
            unawaited(_serializar(_restaurar).catchError((_) {}));
          }
        }, onError: (Object _) {});
        _ouvindo = true;
      }
      _pronto = true;
      try {
        final inicial = await FirebaseMessaging.instance.getInitialMessage();
        if (inicial != null) _abrir(inicial);
        await _serializar(_restaurar);
      } catch (_) {
        /* O registro pode ser retomado com a conexão restaurada. */
      }
    } catch (_) {
      _pronto = false;
      _iniciando = null;
    }
  }

  static void _abrir(RemoteMessage message) {
    final dono = Supabase.instance.client.auth.currentUser?.id;
    if (dono == null || message.data['recipient'] != dono) return;
    final post = message.data['post_id'];
    if (post is String) {
      ConvitesStrider.receber(
        Uri(scheme: 'strider', host: 'post', path: '/$post'),
      );
      return;
    }
    final treino = message.data['session_id'];
    if (treino is String) {
      ConvitesStrider.receber(
        Uri(scheme: 'strider', host: 'training', path: '/$treino'),
      );
      return;
    }
    final id = message.data['duel_id'];
    if (id is String) ConvitesStrider.receber(Uri.parse('strider://duel/$id'));
  }

  static Future<void> _restaurar() async {
    if (Supabase.instance.client.auth.currentUser == null ||
        !await _habilitadoNoApp() ||
        !await _permitidoNoSistema()) {
      return;
    }
    await _apresentarNoIos(true);
    await _registrarDispositivo();
  }

  static Future<bool> _registrarDispositivo({bool aguardarApns = false}) async {
    final messaging = FirebaseMessaging.instance;
    await messaging.setAutoInitEnabled(true);
    if (ios) {
      var apns = await messaging.getAPNSToken();
      if (aguardarApns) {
        for (var tentativa = 0; apns == null && tentativa < 6; tentativa++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
          apns = await messaging.getAPNSToken();
        }
      }
      if (apns == null) return false;
    }
    final token = await messaging.getToken().timeout(
      const Duration(seconds: 12),
    );
    if (token == null || token.isEmpty) return false;
    await _registrar(token);
    return _token == token;
  }

  static Future<void> _registrar(String token) async {
    final client = Supabase.instance.client;
    final dono = client.auth.currentUser?.id;
    if (dono == null) return;
    await client
        .rpc(
          'strider_register_push',
          params: {
            'p_token': token,
            'p_platform': ios ? 'ios' : 'android',
            'p_enabled': true,
          },
        )
        .timeout(const Duration(seconds: 12));
    if (client.auth.currentUser?.id != dono) {
      await FirebaseMessaging.instance.deleteToken();
      return;
    }
    _token = token;
    _dono = dono;
  }

  static Future<bool> estaAtivo() async {
    await iniciar();
    if (!_pronto) return false;
    try {
      return await _serializar(() async {
        final ativo = await _habilitadoNoApp() && await _permitidoNoSistema();
        if (ativo && _token == null) {
          unawaited(_serializar(_restaurar).catchError((_) {}));
        }
        return ativo;
      });
    } catch (_) {
      return false;
    }
  }

  static Future<EstadoNotificacoes> estadoNesteDispositivo() async {
    if (!configurado) return EstadoNotificacoes.semConfiguracao;
    await iniciar();
    if (!_pronto) return EstadoNotificacoes.falha;
    try {
      return await _serializar(() async {
        final autorizacao = await _autorizacao();
        if (autorizacao == AuthorizationStatus.denied) {
          return EstadoNotificacoes.bloqueadas;
        }
        if (!await _habilitadoNoApp() ||
            autorizacao == AuthorizationStatus.notDetermined) {
          return EstadoNotificacoes.desativadas;
        }
        if (!await _permitidoNoSistema()) return EstadoNotificacoes.bloqueadas;
        final dono = Supabase.instance.client.auth.currentUser?.id;
        if (dono == null) return EstadoNotificacoes.desativadas;
        if (_token == null || _dono != dono) await _restaurar();
        return _token != null &&
                _dono == dono &&
                Supabase.instance.client.auth.currentUser?.id == dono
            ? EstadoNotificacoes.ativas
            : EstadoNotificacoes.falha;
      });
    } catch (_) {
      return EstadoNotificacoes.falha;
    }
  }

  static Future<ResultadoPush> ativar() async {
    await iniciar();
    if (!_pronto) return ResultadoPush.falha;
    try {
      return await _serializar(() async {
        if (!await _permitidoNoSistema()) {
          await FirebaseMessaging.instance.requestPermission();
          if (!await _permitidoNoSistema()) {
            return ResultadoPush.permissaoNegada;
          }
        }
        final dono = Supabase.instance.client.auth.currentUser?.id;
        if (dono == null) return ResultadoPush.falha;
        final preferencias = await SharedPreferences.getInstance();
        final registrado = await _registrarDispositivo(aguardarApns: true);
        if (!registrado ||
            _dono != dono ||
            Supabase.instance.client.auth.currentUser?.id != dono) {
          return ResultadoPush.falha;
        }
        await _apresentarNoIos(true);
        if (!await preferencias.setBool(_preferencia, true)) {
          await _desregistrar();
          return ResultadoPush.falha;
        }
        return ResultadoPush.sucesso;
      });
    } catch (_) {
      return ResultadoPush.falha;
    }
  }

  // Sair da conta remove o registro, preservando a escolha deste aparelho.
  static Future<void> desativar() async {
    if (!configurado || !_pronto) return;
    await _serializar(_desregistrar);
  }

  static Future<ResultadoPush> desativarNesteDispositivo() async {
    await iniciar();
    if (!_pronto) return ResultadoPush.falha;
    try {
      return await _serializar(() async {
        final preferencias = await SharedPreferences.getInstance();
        if (!await preferencias.setBool(_preferencia, false)) {
          return ResultadoPush.falha;
        }
        return await _desregistrar()
            ? ResultadoPush.sucesso
            : ResultadoPush.falha;
      });
    } catch (_) {
      return ResultadoPush.falha;
    }
  }

  static Future<bool> _desregistrar() async {
    final token = _token;
    _token = null;
    var removido = false;
    try {
      if (token != null &&
          Supabase.instance.client.auth.currentUser?.id == _dono) {
        await Supabase.instance.client
            .rpc(
              'strider_register_push',
              params: {
                'p_token': token,
                'p_platform': ios ? 'ios' : 'android',
                'p_enabled': false,
              },
            )
            .timeout(const Duration(seconds: 5));
        removido = true;
      }
    } catch (_) {
      /* Se o servidor estiver indisponível, o FCM ainda pode invalidar o token. */
    }
    try {
      await FirebaseMessaging.instance
          .setAutoInitEnabled(false)
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
    try {
      await FirebaseMessaging.instance.deleteToken().timeout(
        const Duration(seconds: 5),
      );
      removido = true;
    } catch (_) {}
    try {
      await _apresentarNoIos(false);
    } catch (_) {}
    _dono = null;
    return removido;
  }
}
