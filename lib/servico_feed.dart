import 'dart:async';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'servico_armazenamento.dart';

class ServicoFeed {
  ServicoFeed() : client = Supabase.instance.client {
    owner = client.auth.currentUser?.id;
  }
  final SupabaseClient client;
  late final String? owner;

  void conferir() {
    if (owner == null || owner != client.auth.currentUser?.id) {
      throw StateError('Entre na sua conta para acessar sua rede.');
    }
  }

  Future<dynamic> chamar(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async {
    conferir();
    final result = await client
        .rpc(fn, params: params)
        .timeout(const Duration(seconds: 25));
    conferir();
    return result;
  }

  Future<Map<String, dynamic>> pagina(
    String fn, [
    Map<String, dynamic> params = const {},
  ]) async => Map<String, dynamic>.from(await chamar(fn, params) as Map);

  Future<void> seguir(String target, bool ativo) async => chamar(
    'strider_follow',
    {'p_expected_user': owner, 'p_target': target, 'p_follow': ativo},
  );

  Future<int> contarMensagensNaoLidasClan(
    String clan, {
    DateTime? lidaEm,
    String? ultimaMensagem,
  }) async {
    conferir();
    var query = client
        .from('strider_clan_messages')
        .count(CountOption.exact)
        .eq('clan_id', clan)
        .eq('kind', 'message')
        .neq('sender_id', owner!);
    if (lidaEm != null && ultimaMensagem != null) {
      final data = lidaEm.toUtc().toIso8601String();
      query = query.or(
        'created_at.gt.$data,and(created_at.eq.$data,id.gt.$ultimaMensagem)',
      );
    }
    final count = await query.timeout(const Duration(seconds: 25));
    conferir();
    return count;
  }

  Stream<void> observarClan(String id) => _observarTabelas([
    'strider_clan_members',
    'strider_clan_requests',
    'strider_social_invites',
    'strider_clans',
    'strider_clan_messages',
  ], clan: id);
  Stream<void> observarGrupos() =>
      _observarTabelas(['strider_clan_members', 'strider_clans']);
  Stream<void> _observarTabelas(List<String> tables, {String? clan}) {
    late final StreamController<void> events;
    final channel = client.channel(
      'clans-${DateTime.now().microsecondsSinceEpoch}',
    );
    events = StreamController<void>(
      onListen: () {
        for (final table in tables) {
          channel.onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            callback: (payload) {
              final row = payload.newRecord.isNotEmpty
                  ? payload.newRecord
                  : payload.oldRecord;
              final target = table == 'strider_clans'
                  ? row['id']
                  : row['clan_id'] ?? row['target'];
              if (clan != null && target != null && target != clan) return;
              if (owner == client.auth.currentUser?.id && !events.isClosed) {
                events.add(null);
              }
            },
          );
        }
        var inscrito = false;
        channel.subscribe((status, _) {
          if (status != RealtimeSubscribeStatus.subscribed) return;
          if (inscrito &&
              clan != null &&
              owner == client.auth.currentUser?.id &&
              !events.isClosed) {
            events.add(null);
          }
          inscrito = true;
        });
      },
      onCancel: () async {
        await client.removeChannel(channel);
      },
    );
    return events.stream;
  }

  Stream<void> observarRede() {
    late final StreamController<void> eventos;
    final canal = client.channel(
      'rede-${DateTime.now().microsecondsSinceEpoch}',
    );
    eventos = StreamController<void>(
      onListen: () {
        for (final table in ['strider_follows', 'strider_social_invites']) {
          canal.onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            callback: (_) {
              if (owner == client.auth.currentUser?.id && !eventos.isClosed) {
                eventos.add(null);
              }
            },
          );
        }
        canal.subscribe();
      },
      onCancel: () async {
        await client.removeChannel(canal);
      },
    );
    return eventos.stream;
  }

  Future<List<Map<String, dynamic>>> convitesRecebidos() async =>
      List<Map<String, dynamic>>.from(
        await chamar('strider_connection_inbox') as List,
      );
  Future<void> dispensarConvite(Map<String, dynamic> convite) async {
    conferir();
    if (convite['kind'] == 'clan') return;
    await client
        .from('strider_social_invites')
        .delete()
        .eq('recipient', owner!)
        .eq('sender', convite['sender'])
        .eq('kind', convite['kind'])
        .eq('target', convite['target']);
  }

  Future<String> regiao() async {
    conferir();
    final row = await client
        .from('strider_profiles')
        .select('social_region')
        .eq('user_id', owner!)
        .maybeSingle()
        .timeout(const Duration(seconds: 5));
    conferir();
    return row?['social_region'] as String? ?? '';
  }

  Future<void> salvarRegiao(String value) async => chamar(
    'strider_feed_region',
    {'p_expected_user': owner, 'p_region': value.trim()},
  );

  Future<void> publicar({
    required String id,
    required String run,
    required String caption,
    required String visibility,
    required String region,
    required bool shareRoute,
    String? photo,
  }) async {
    conferir();
    await ServicoArmazenamento.sincronizar();
    conferir();
    await chamar('strider_publish_post', {
      'p_expected_user': owner,
      'p_id': id,
      'p_run': run,
      'p_caption': caption,
      'p_visibility': visibility,
      'p_region': region,
      'p_share_route': shareRoute,
      'p_photo': photo,
    });
  }

  static Future<File> arquivoRascunhoFeed({required bool video}) async {
    final base = await getApplicationSupportDirectory();
    final pasta = await Directory(
      '${base.path}/pending_feed_posts',
    ).create(recursive: true);
    return File('${pasta.path}/${const Uuid().v4()}.${video ? 'mp4' : 'png'}');
  }

  static Future<void> apagarRascunhoFeed(String caminho) async {
    try {
      await File(caminho).delete();
    } on FileSystemException {
      // Um anexo já removido não impede o fechamento do editor.
    }
  }

  Future<bool> publicarComFila(String id, Map<String, dynamic> dados) async {
    conferir();
    return ServicoArmazenamento.enfileirarPublicacao(owner!, {
      ...dados,
      'id': id,
    });
  }

  Future<Map<String, dynamic>> curtir(String post, bool liked) => pagina(
    'strider_like_post',
    {'p_expected_user': owner, 'p_post': post, 'p_liked': liked},
  );

  Future<void> comentar(String post, String id, String body) async =>
      chamar('strider_comment_post', {
        'p_expected_user': owner,
        'p_post': post,
        'p_id': id,
        'p_body': body.trim(),
      });

  Future<Map<String, dynamic>> excluirComentario(String post, String id) =>
      pagina('strider_delete_comment', {
        'p_expected_user': owner,
        'p_post': post,
        'p_id': id,
      });

  Stream<void> observarFeed() {
    late StreamController<void> eventos;
    final canal = client.channel(
      'feed-${DateTime.now().microsecondsSinceEpoch}',
    );
    eventos = StreamController<void>(
      onListen: () {
        for (final tabela in [
          'strider_posts',
          'strider_post_likes',
          'strider_post_comments',
          'strider_follows',
          'strider_blocks',
        ]) {
          canal.onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: tabela,
            callback: (_) {
              if (!eventos.isClosed && owner == client.auth.currentUser?.id) {
                eventos.add(null);
              }
            },
          );
        }
        canal.subscribe();
      },
      onCancel: () async {
        await client.removeChannel(canal);
      },
    );
    return eventos.stream;
  }
}

List<Map<String, dynamic>> itensFeed(Map<String, dynamic> page) =>
    (page['items'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
