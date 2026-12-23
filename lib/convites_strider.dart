import 'dart:async';
import 'acompanhamento_corrida.dart';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ConvitesStrider {
  static final pendente = ValueNotifier<Uri?>(null);
  static StreamSubscription<Uri>? _subscription;
  static Future<void> _gravacao = Future.value();
  static const _chaveDuelo = 'strider.convite_duelo_pendente';
  static final _paginaDuelo = Uri.tryParse(
    const String.fromEnvironment(
      'STRIDER_DUEL_INVITE_PAGE',
      defaultValue: 'https://liipegouvea10.github.io/Strider/convite/',
    ),
  );
  static bool get _paginaConfigurada =>
      _paginaDuelo?.scheme == 'https' && _paginaDuelo!.host.isNotEmpty;

  static void _salvarDuelo(Uri? uri) {
    _gravacao = _gravacao
        .then((_) async {
          final prefs = await SharedPreferences.getInstance();
          if (uri == null) {
            await prefs.remove(_chaveDuelo);
          } else {
            await prefs.setString(_chaveDuelo, uri.toString());
          }
        })
        .catchError((Object _) {});
  }

  static void consumir() {
    pendente.value = null;
    _salvarDuelo(null);
  }

  static Future<void> iniciar() async {
    final links = AppLinks();
    _subscription ??= links.uriLinkStream.listen(receber);
    final inicial = await links.getInitialLink();
    if (inicial != null) {
      receber(inicial);
    } else if (pendente.value == null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final salvo = interpretar(prefs.getString(_chaveDuelo) ?? '');
        if (pendente.value == null &&
            (salvo?.host == 'duel' || salvo?.host == 'challenge')) {
          pendente.value = salvo;
        }
      } catch (_) {
        // Um novo link ainda pode ser aberto normalmente.
      }
    }
  }

  static void receber(Uri uri) {
    if (uri.scheme == 'strider' &&
        uri.host == 'run' &&
        uri.pathSegments.isEmpty) {
      AcompanhamentoCorrida.solicitarRetorno();
      return;
    }
    if (uri.scheme == 'strider' &&
        uri.host == 'training' &&
        uri.pathSegments.length == 1 &&
        interpretar('strider://duel/${uri.pathSegments.single}') != null) {
      pendente.value = uri;
      return;
    }
    final convite = interpretar(uri.toString());
    if (convite != null) {
      if (convite.host == 'duel' || convite.host == 'challenge') {
        _salvarDuelo(convite);
      }
      pendente.value = convite;
    }
  }

  static Uri linkDuelo(String id) => _paginaConfigurada
      ? _paginaDuelo!.replace(queryParameters: {'duel': id})
      : Uri.https(
          'kmocmybjhlcqxwujfbsq.supabase.co',
          '/functions/v1/strider-public/invite',
          {'duel': id},
        );

  static Uri linkDesafio(String id) => _paginaConfigurada
      ? _paginaDuelo!.replace(queryParameters: {'challenge': id})
      : Uri.https(
          'kmocmybjhlcqxwujfbsq.supabase.co',
          '/functions/v1/strider-public/invite',
          {'challenge': id},
        );

  static Uri? interpretar(String text) {
    final u = Uri.tryParse(text.trim());
    if (u == null) return null;
    Uri? convite;
    if (u.scheme == 'strider' &&
        (u.host == 'duel' ||
            u.host == 'clan' ||
            u.host == 'profile' ||
            u.host == 'post' ||
            u.host == 'challenge')) {
      convite = u;
    } else if (_paginaConfigurada &&
        u.scheme == 'https' &&
        u.authority == _paginaDuelo!.authority &&
        u.path == _paginaDuelo!.path &&
        (u.queryParameters.containsKey('duel') ||
            u.queryParameters.containsKey('challenge'))) {
      final kind = u.queryParameters.containsKey('duel') ? 'duel' : 'challenge';
      convite = Uri(
        scheme: 'strider',
        host: kind,
        path: '/${u.queryParameters[kind]}',
      );
    } else if (u.scheme == 'https' &&
        u.host == 'kmocmybjhlcqxwujfbsq.supabase.co' &&
        u.path == '/functions/v1/strider-public/invite') {
      for (final kind in ['duel', 'clan', 'profile', 'post', 'challenge']) {
        final id = u.queryParameters[kind];
        if (id != null) {
          convite = Uri(scheme: 'strider', host: kind, path: '/$id');
        }
      }
    }
    if (convite == null ||
        convite.pathSegments.length != 1 ||
        !RegExp(
          r'^[a-fA-F0-9]{8}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{4}-[a-fA-F0-9]{12}$',
        ).hasMatch(convite.pathSegments.single)) {
      return null;
    }
    return convite;
  }

  /// O código exibido nos convites é o identificador completo do duelo.
  static Uri? interpretarCodigo(String text) {
    final value = text.trim();
    return interpretar(value) ?? interpretar('strider://duel/$value');
  }
}
