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

  Future<void> amizade(String target, String action) async => chamar(
    'strider_friend_action',
    {'p_expected_user': owner, 'p_target': target, 'p_action': action},
  );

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
}

List<Map<String, dynamic>> itensFeed(Map<String, dynamic> page) =>
    (page['items'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
