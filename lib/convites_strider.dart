import 'dart:async';
import 'acompanhamento_corrida.dart';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

class ConvitesStrider {
  static final pendente = ValueNotifier<Uri?>(null);
  static StreamSubscription<Uri>? _subscription;
  static Future<void> iniciar() async {
    final links = AppLinks();
    _subscription ??= links.uriLinkStream.listen(receber);
    final inicial = await links.getInitialLink();
    if (inicial != null) receber(inicial);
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
    if (convite != null) pendente.value = convite;
  }

  static Uri linkDuelo(String id) => Uri.https(
    'kmocmybjhlcqxwujfbsq.supabase.co',
    '/functions/v1/strider-public/invite',
    {'duel': id},
  );

  static Uri? interpretar(String text) {
    final u = Uri.tryParse(text.trim());
    if (u == null) return null;
    Uri? convite;
    if (u.scheme == 'strider' &&
        (u.host == 'duel' ||
            u.host == 'clan' ||
            u.host == 'profile' ||
            u.host == 'post')) {
      convite = u;
    } else if (u.scheme == 'https' &&
        u.host == 'kmocmybjhlcqxwujfbsq.supabase.co' &&
        u.path == '/functions/v1/strider-public/invite') {
      for (final kind in ['duel', 'clan', 'profile', 'post']) {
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
