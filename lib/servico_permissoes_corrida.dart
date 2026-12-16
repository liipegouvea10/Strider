import 'package:flutter_activity_recognition/flutter_activity_recognition.dart'
    as motion;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

class PermissoesCorrida {
  static const _channel = MethodChannel('strider/location_permissions');
  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  Future<Map<String, dynamic>?> diagnosticoAndroid() async {
    if (!android) return null;
    try {
      return await _channel.invokeMapMethod<String, dynamic>('trackingStatus');
    } catch (_) {
      return null;
    }
  }

  Future<bool?> notificacoesAtivas() async =>
      (await diagnosticoAndroid())?['notifications'] as bool?;
  Future<bool?> bateriaSemOtimizacao() async =>
      (await diagnosticoAndroid())?['batteryExempt'] as bool?;
  Future<motion.ActivityPermission> estadoMovimento() =>
      motion.FlutterActivityRecognition.instance.checkPermission();

  Future<motion.ActivityPermission> solicitarMovimento() =>
      motion.FlutterActivityRecognition.instance.requestPermission();

  Future<LocationPermission> estado() => Geolocator.checkPermission();
  Future<bool> gpsAtivo() => Geolocator.isLocationServiceEnabled();
  Stream<ServiceStatus> get alteracoesGps => android || ios
      ? Geolocator.getServiceStatusStream()
      : const Stream.empty();

  Future<void> abrirLocalizacao() async {
    if (!await Geolocator.openLocationSettings()) {
      throw StateError('Ajustes de localização indisponíveis.');
    }
  }

  Future<LocationPermission> solicitarDuranteUso() =>
      Geolocator.requestPermission();
  Future<void> solicitarNotificacoes() async {
    if (android) await _channel.invokeMethod<void>('requestNotifications');
  }

  // Compatibility with callers of the previous API; never requests Always.
  Future<void> solicitarSegundoPlano() => solicitarNotificacoes();
  Future<void> abrirNotificacoes() async {
    if (android) {
      await _channel.invokeMethod<void>('openNotificationSettings');
    }
  }

  /// Describes the destination opened, never a permission grant.
  Future<String> abrirBateria() async {
    if (!android) return 'unsupported';
    return await _channel.invokeMethod<String>('openBatterySettings') ??
        'unavailable';
  }

  Future<void> abrirConfiguracoes() async {
    if (!await Geolocator.openAppSettings()) {
      throw StateError('Configurações indisponíveis.');
    }
  }
}
