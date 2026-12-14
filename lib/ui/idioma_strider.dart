import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum IdiomaStrider {
  sistema(null, '🌐', ''),
  portugues(Locale('pt', 'BR'), '🇧🇷', 'Português (Brasil)'),
  ingles(Locale('en', 'US'), '🇺🇸', 'English (US)'),
  espanhol(Locale('es'), '🇪🇸', 'Español');

  const IdiomaStrider(this.locale, this.icone, this.nome);
  final Locale? locale;
  final String icone, nome;

  static const chave = 'strider.app_language';
  static final atual = ValueNotifier(IdiomaStrider.sistema);
  static const suportados = [
    Locale('pt', 'BR'),
    Locale('en', 'US'),
    Locale('es'),
  ];

  static Locale get localeEfetivo =>
      atual.value.locale ??
      basicLocaleListResolution(
        PlatformDispatcher.instance.locales,
        suportados,
      );

  static Future<void> carregar() async {
    final prefs = await SharedPreferences.getInstance();
    final salvo = prefs.getString(chave);
    atual.value = values.firstWhere(
      (idioma) => idioma.locale?.languageCode == salvo,
      orElse: () => sistema,
    );
  }

  static Future<bool> selecionar(IdiomaStrider idioma) async {
    final prefs = await SharedPreferences.getInstance();
    final codigo = idioma.locale?.languageCode;
    final salvo = codigo == null
        ? await prefs.remove(chave)
        : await prefs.setString(chave, codigo);
    if (salvo) atual.value = idioma;
    return salvo;
  }
}
