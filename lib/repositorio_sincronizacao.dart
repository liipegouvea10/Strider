import 'package:strider/modelos/modalidade_atividade.dart';

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'servico_social.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SnapshotRemoto {
  final Map<String, dynamic> perfil;
  final List<Map<String, dynamic>> corridas;
  const SnapshotRemoto(this.perfil, this.corridas);
}

abstract interface class RepositorioSincronizacao {
  String? get usuarioAtual;
  Future<void> enviar(
    String usuario,
    String tipo,
    String id,
    Map<String, dynamic> dados,
  );
  Future<SnapshotRemoto> recuperar();
}

class RepositorioSupabase implements RepositorioSincronizacao {
  final SupabaseClient cliente;
  RepositorioSupabase(this.cliente);
  @override
  String? get usuarioAtual => cliente.auth.currentUser?.id;

  @override
  Future<void> enviar(
    String usuario,
    String tipo,
    String id,
    Map<String, dynamic> dados,
  ) async {
    if (usuarioAtual != usuario) throw StateError('A conta mudou.');
    if (tipo == 'buy_frame') {
      return; // Descarta somente operações pendentes do catálogo aposentado.
    }
    try {
      if (tipo == 'pending_feed_posts') {
        await _publicarFeed(usuario, id, dados);
      } else if (tipo == 'activity') {
        final details = Map<String, dynamic>.from(dados['details'] as Map);
        final uploaded = <Map<String, String>>[];
        final media = details['media'] as List? ?? [];
        for (var i = 0; i < media.length; i++) {
          if (usuarioAtual != usuario) throw StateError('A conta mudou.');
          final m = Map<String, dynamic>.from(media[i] as Map);
          if (m['storage'] != null) {
            uploaded.add({
              'storage': m['storage'] as String,
              'kind': m['kind'] as String,
            });
            continue;
          }
          final file = File(m['path'] as String);
          final ext = file.path.split('.').last.toLowerCase();
          final mime = {
            'jpg': 'image/jpeg',
            'jpeg': 'image/jpeg',
            'png': 'image/png',
            'webp': 'image/webp',
            'heic': 'image/heic',
            'heif': 'image/heif',
            'mp4': 'video/mp4',
            'mov': 'video/quicktime',
            'webm': 'video/webm',
          }[ext];
          if (mime == null) {
            throw const OperacaoRejeitada('Formato de mídia não suportado.');
          }
          final photo = m['kind'] == 'photo';
          final path = '$usuario/${dados['id']}/$i.${photo ? 'png' : ext}';
          try {
            if (photo) {
              final bytes = await compute(prepararFoto, {
                'bytes': await file.readAsBytes(),
                'circle': false,
              });
              await cliente.storage
                  .from('strider-activities')
                  .uploadBinary(
                    path,
                    bytes,
                    fileOptions: const FileOptions(contentType: 'image/png'),
                  )
                  .timeout(const Duration(seconds: 90));
            } else {
              await cliente.storage
                  .from('strider-activities')
                  .upload(
                    path,
                    file,
                    fileOptions: FileOptions(contentType: mime),
                  )
                  .timeout(const Duration(seconds: 90));
            }
          } on StorageException catch (e) {
            if (e.statusCode != '409' && e.error != 'Duplicate') rethrow;
          }
          uploaded.add({'storage': path, 'kind': m['kind'] as String});
        }
        if (usuarioAtual != usuario) throw StateError('A conta mudou.');
        details['media'] = uploaded;
        await cliente
            .rpc(
              'strider_save_activity_details',
              params: {
                'p_expected_user': usuario,
                'p_run': dados['id'],
                'p_data': {...dados, 'details': details},
              },
            )
            .timeout(const Duration(seconds: 20));
      } else if (tipo == 'hide_activity') {
        await cliente
            .rpc('strider_hide_activity', params: {'p_run': dados['id']})
            .timeout(const Duration(seconds: 20));
      } else if (tipo == 'run') {
        await cliente
            .rpc(
              'strider_submit_run_v3',
              params: {
                'p_expected_user': usuario,
                'p_id': dados['id'],
                'p_recorded_at': dados['data'],
                'p_distancia_km': dados['distanciaKm'],
                'p_segundos_totais': dados['segundosTotais'],
                'p_rota': dados['rota'],
                'p_use_boost': dados['boostSolicitado'] == true,
                'p_offset_minutes': dados['offsetMinutos'],
                'p_started_at': dados['iniciadaEm'],
              },
            )
            .timeout(const Duration(seconds: 20));
      } else {
        await cliente
            .rpc(
              'strider_apply_operation',
              params: {
                'p_expected_user': usuario,
                'p_id': id,
                'p_kind': tipo,
                'p_payload': dados,
              },
            )
            .timeout(const Duration(seconds: 20));
      }
    } on PostgrestException catch (erro) {
      if (tipo == 'pending_feed_posts' &&
          (['22023', '23514', '23505'].contains(erro.code) ||
              [
                'Invalid post',
                'Invalid photo',
                'Invalid media',
                'Invalid social media',
                'Video exceeds 15 seconds',
                'Conflicting publication',
                'Conflicting post',
                'Sync run first',
              ].contains(erro.message))) {
        throw OperacaoRejeitada(erro.message);
      }
      if (erro.code == '22023' ||
          erro.code == '23514' ||
          (erro.code == 'P0001' &&
              [
                'Insufficient coins',
                'Invalid run',
                'Run id already used with different data',
              ].contains(erro.message))) {
        throw OperacaoRejeitada(erro.message);
      }
      rethrow;
    }
  }

  Future<void> _publicarFeed(
    String usuario,
    String id,
    Map<String, dynamic> dados,
  ) async {
    final corrida = dados['run'] as String?;
    final arquivo = dados['arquivo'] as String?;
    final video = dados['kind'] == 'video';
    String? caminho;
    if (arquivo != null) {
      final bucket = corrida == null ? 'strider-social' : 'strider-media';
      caminho = '$usuario/$id.${video ? 'mp4' : 'png'}';
      // Após um timeout a mídia pode já existir. Reutiliza o mesmo caminho.
      final file = File(arquivo);
      if (!await file.exists()) {
        throw const OperacaoRejeitada(
          'O anexo local não está mais disponível.',
        );
      }
      await cliente
          .rpc('strider_ensure_profile')
          .timeout(const Duration(seconds: 20));
      if (usuarioAtual != usuario) throw StateError('A conta mudou.');
      try {
        await cliente.storage
            .from(bucket)
            .upload(
              caminho,
              file,
              fileOptions: FileOptions(
                contentType: video ? 'video/mp4' : 'image/png',
              ),
            )
            .timeout(const Duration(seconds: 90));
      } on StorageException catch (e) {
        if (e.statusCode != '409' && e.error != 'Duplicate') rethrow;
      }
      if (usuarioAtual != usuario) throw StateError('A conta mudou.');
      if (corrida != null) {
        try {
          await cliente
              .rpc(
                'strider_register_media',
                params: {'p_path': caminho, 'p_kind': 'post'},
              )
              .timeout(const Duration(seconds: 20));
        } on PostgrestException catch (e) {
          if (e.code != '23505') rethrow;
          final existente = await cliente
              .from('strider_media')
              .select('path')
              .eq('path', caminho)
              .eq('owner_id', usuario)
              .eq('kind', 'post')
              .maybeSingle()
              .timeout(const Duration(seconds: 20));
          if (existente == null) rethrow;
        }
      }
    }
    if (usuarioAtual != usuario) throw StateError('A conta mudou.');
    final compartilharMapa = corrida != null && dados['share_map'] == true;
    final publicar = corrida == null
        ? 'strider_publish_social'
        : compartilharMapa
        ? 'strider_publish_post_with_map'
        : 'strider_publish_post';
    await cliente
        .rpc(
          publicar,
          params: {
            'p_expected_user': usuario,
            'p_id': id,
            'p_caption': dados['caption'],
            if (corrida == null)
              'p_media': [
                if (caminho != null)
                  {
                    'storage': caminho,
                    'kind': video ? 'video' : 'photo',
                    if (video) 'duration': dados['duration'],
                  },
              ]
            else ...{
              'p_run': corrida,
              'p_photo': caminho,
              'p_visibility': dados['visibility'],
              'p_region': dados['region'],
              'p_share_route': dados['share_route'],
              if (compartilharMapa) 'p_share_map': true,
            },
          },
        )
        .timeout(const Duration(seconds: 25));
  }

  @override
  Future<SnapshotRemoto> recuperar() async {
    final usuario = usuarioAtual;
    if (usuario == null) throw StateError('Sessão necessária.');
    void conferirUsuario() {
      if (usuarioAtual != usuario) {
        throw StateError('A conta mudou durante a sincronização.');
      }
    }

    await cliente
        .rpc('strider_ensure_profile')
        .timeout(const Duration(seconds: 20));
    conferirUsuario();
    for (var tentativa = 0; tentativa < 3; tentativa++) {
      Map<String, dynamic>? perfil;
      String? revisao;
      String? antesData;
      String? antesId;
      final corridas = <Map<String, dynamic>>[];
      while (true) {
        conferirUsuario();
        final pagina = Map<String, dynamic>.from(
          await cliente
                  .rpc(
                    'strider_sync_page',
                    params: {
                      'p_before_date': antesData,
                      'p_before_id': antesId,
                      'p_limit': 25,
                    },
                  )
                  .timeout(const Duration(seconds: 20))
              as Map,
        );
        conferirUsuario();
        final atual = Map<String, dynamic>.from(pagina['profile'] as Map);
        if (atual['user_id'] != usuario) {
          throw StateError('Resposta de outra conta.');
        }
        final versao = atual['revision'].toString();
        if (revisao != null && versao != revisao) break;
        revisao = versao;
        perfil = atual;
        final itens = (pagina['runs'] as List).map((item) {
          final r = Map<String, dynamic>.from(item as Map);
          if (r['user_id'] != usuario) {
            throw StateError('Corrida de outra conta.');
          }
          final km = (r['distancia_km'] as num).toDouble();
          final segundos = r['segundos_totais'] as int;
          final pace = (segundos / km).round();
          return <String, dynamic>{
            if (r['boost_requested'] == true) 'boostSolicitado': true,
            if ((r['coin_bonus'] as num? ?? 0) > 0)
              'bonusMoedas': r['coin_bonus'],
            if (r['watch_platform'] != null)
              'device_source': {
                'kind': 'paired_watch',
                'platform': r['watch_platform'],
              },
            'id': r['id'],
            'data': r['recorded_at'],
            if (r['local_utc_offset_minutes'] != null)
              'offsetMinutos': r['local_utc_offset_minutes'],
            if (r['started_at'] != null) 'iniciadaEm': r['started_at'],
            'distanciaKm': km,
            'segundosTotais': segundos,
            'paceMedio':
                "${pace ~/ 60}'${(pace % 60).toString().padLeft(2, '0')}\"/km",
            'rota': r['rota'],
          };
        }).toList();
        corridas.addAll(itens);
        if (itens.length < 25) {
          var offset = 0;
          while (true) {
            final rows = await cliente
                .from('strider_activity_details')
                .select()
                .eq('user_id', usuario)
                .order('run_id')
                .range(offset, offset + 99)
                .timeout(const Duration(seconds: 20));
            conferirUsuario();
            for (final row in rows) {
              final details = Map<String, dynamic>.from(row['details'] as Map);
              final modalidade = ModalidadeAtividade.de(
                details['activity_type'],
              );
              final found = corridas.indexWhere(
                (r) => r['id'] == row['run_id'],
              );
              if (found >= 0) {
                corridas[found]['atividade'] = details;
              } else if (!modalidade.pontuaCorrida) {
                corridas.add({
                  'id': row['run_id'],
                  'data': row['recorded_at'],
                  'distanciaKm': row['km'],
                  'segundosTotais': row['seconds'],
                  'paceMedio': modalidade.ritmoOuVelocidade(
                    row['km'] as num,
                    ModalidadeAtividade.segundosEmMovimento({
                      'atividade': details,
                    }, row['seconds'] as num),
                  ),
                  'rota': row['route'],
                  'atividade': details,
                });
              }
            }
            if (rows.length < 100) break;
            offset += 100;
          }
          final ocultas = List<String>.from(
            await cliente.rpc('strider_hidden_activities') as List,
          );
          conferirUsuario();
          for (final corrida in corridas) {
            if (ocultas.contains(corrida['id'])) corrida['_oculta'] = true;
          }
          return SnapshotRemoto({
            'fisico': pagina['physical_profile'],
            'moedas': (perfil['coins'] as num? ?? perfil['moedas'] as num)
                .toInt(),
            'nivel': perfil['nivel'],
            'xp': perfil['xp'],
            'kmTotal': (perfil['km_total'] as num).toDouble(),
            'prestigio': (perfil['prestige'] as num?)?.toInt() ?? 0,
            'prestigioBaseKm':
                (perfil['prestige_base_km'] as num?)?.toDouble() ?? 0,
            'corridas': perfil['corridas'],
            'nome': perfil['nome'],
            'avatar': perfil['avatar'],
            'molduraEquipada': perfil['moldura_equipada'],
            'moldurasCompradas': List<String>.from(
              perfil['molduras_compradas'] as List,
            ),
          }, corridas);
        }
        antesData = itens.last['data'] as String;
        antesId = itens.last['id'] as String;
      }
    }
    throw StateError(
      'A conta foi atualizada em outro aparelho. Tente novamente.',
    );
  }
}

class OperacaoRejeitada implements Exception {
  final String mensagem;
  const OperacaoRejeitada(this.mensagem);
}
