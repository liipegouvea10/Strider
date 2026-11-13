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
  Future<LocationPermission> estado() => Geolocator.checkPermission();
  Future<bool> gpsAtivo() => Geolocator.isLocationServiceEnabled();
  Future<void> abrirLocalizacao() async {
    await Geolocator.openLocationSettings();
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
