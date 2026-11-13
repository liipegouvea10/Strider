import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

abstract final class ConfiguracaoMapbox {
  static const token = String.fromEnvironment('MAPBOX_ACCESS_TOKEN');
  static bool get configurado => tokenValido(token);
  static bool tokenValido(String value) =>
      value.trim().startsWith('pk.') && value.trim().length > 20;
  static void iniciar() {
    if (configurado) MapboxOptions.setAccessToken(token.trim());
  }
}
