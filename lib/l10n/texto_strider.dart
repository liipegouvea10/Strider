import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'catalogo.dart';

class IdiomaInterface {
  const IdiomaInterface._(this.locale);

  final Locale locale;
  static const delegate = _IdiomaInterfaceDelegate();

  static Locale de(BuildContext context) =>
      Localizations.of<IdiomaInterface>(context, IdiomaInterface)?.locale ??
      const Locale('pt', 'BR');
}

class _IdiomaInterfaceDelegate extends LocalizationsDelegate<IdiomaInterface> {
  const _IdiomaInterfaceDelegate();

  @override
  bool isSupported(Locale locale) =>
      const ['pt', 'en', 'es'].contains(locale.languageCode);

  @override
  Future<IdiomaInterface> load(Locale locale) =>
      SynchronousFuture(IdiomaInterface._(locale));

  @override
  bool shouldReload(_IdiomaInterfaceDelegate old) => false;
}

String mensagemStrider(
  BuildContext context,
  String mensagem, [
  Map<String, Object> valores = const {},
]) {
  final idioma = IdiomaInterface.de(context).languageCode;
  final traduzida = catalogoStrider[mensagem];
  final modelo = switch (idioma) {
    'en' => traduzida?.$1 ?? mensagem,
    'es' => traduzida?.$2 ?? mensagem,
    _ => mensagem,
  };
  if (valores.isEmpty) return modelo;
  return modelo.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) {
    return valores[m.group(1)]?.toString() ?? m.group(0)!;
  });
}

/// Rótulo da interface. Textos escritos pelos corredores usam [Text].
class TextoStrider extends Text {
  const TextoStrider(
    super.data, {
    super.key,
    super.style,
    super.strutStyle,
    super.textAlign,
    super.textDirection,
    super.locale,
    super.softWrap,
    super.overflow,
    super.textScaler,
    super.maxLines,
    super.semanticsLabel,
    super.semanticsIdentifier,
    super.textWidthBasis,
    super.textHeightBehavior,
    super.selectionColor,
  });

  @override
  Widget build(BuildContext context) {
    final original = data!;
    final traduzida = mensagemStrider(context, original);
    if (original == traduzida) return super.build(context);
    return Text(
      traduzida,
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel,
      semanticsIdentifier: semanticsIdentifier,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    ).build(context);
  }
}
