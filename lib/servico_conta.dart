import 'social/servico_push.dart';
import 'planilhas/servico_planilhas.dart';
import 'stri/historico_stri.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'servico_armazenamento.dart';

class ServicoConta {
  ServicoConta(this.client);
  final SupabaseClient client;

  Future<void> excluirPermanentemente() async {
    final id = client.auth.currentUser?.id;
    if (id == null) throw StateError('Entre na sua conta para continuar.');
    var excluidaNoServidor = false;
    final anexos = <String>[];
    for (final r in await ServicoArmazenamento.carregarCorridas()) {
      final a = r['atividade'] as Map?;
      for (final m in (a?['media'] as List? ?? []).whereType<Map>()) {
        if (m['path'] is String) anexos.add(m['path'] as String);
      }
    }

    try {
      await ServicoArmazenamento.excluirConta(
        conta: id,
        excluirRemoto: () async {
          for (var batch = 0; batch < 1000; batch++) {
            if (client.auth.currentUser?.id != id) {
              throw StateError('A conta mudou.');
            }
            final paths = List<String>.from(
              await client.rpc('strider_social_media_paths') as List,
            );
            if (paths.isEmpty) break;
            await client.storage.from('strider-social').remove(paths);
            if (batch == 999) {
              throw StateError(
                'Há muitas mídias. Tente novamente para concluir.',
              );
            }
          }
          for (var batch = 0; batch < 1000; batch++) {
            if (client.auth.currentUser?.id != id) {
              throw StateError('A conta mudou.');
            }
            final paths = List<String>.from(
              await client.rpc('strider_activity_media_paths') as List,
            );
            if (paths.isEmpty) break;
            await client.storage.from('strider-activities').remove(paths);
            if (batch == 999) {
              throw StateError(
                'Há muitas mídias. Tente novamente para concluir.',
              );
            }
          }
          // O Storage deve apagar os arquivos físicos antes das linhas do banco.
          for (var batch = 0; batch < 1000; batch++) {
            if (client.auth.currentUser?.id != id) {
              throw StateError('A conta mudou.');
            }
            final result = await client.rpc('strider_delete_media_paths');
            final paths = List<String>.from(result as List);
            if (paths.isEmpty) {
              await client.rpc('strider_delete_account');
              excluidaNoServidor = true;
              return;
            }
            await client.storage.from('strider-media').remove(paths);
          }
          throw StateError('Há muitas mídias. Tente novamente para concluir.');
        },
      );
    } finally {
      if (excluidaNoServidor && anexos.isNotEmpty) {
        try {
          final folder = await getApplicationDocumentsDirectory();
          final root = Directory(folder.path).absolute.path;
          for (final path in anexos) {
            final file = File(path).absolute;
            if (file.parent.path == root &&
                file.uri.pathSegments.last.startsWith('atividade_')) {
              try {
                await file.delete();
              } catch (_) {}
            }
          }
        } catch (_) {
          /* The remote deletion has already completed. */
        }
      }
      if (excluidaNoServidor) {
        try {
          if (client.auth.currentUser?.id == id) {
            await ServicoPush.desativar();
            await client.auth.signOut(scope: SignOutScope.local);
          }
        } finally {
          await Future.wait([
            ServicoPlanilhas(id).limparDadosLocais(),
            HistoricoStri(id).apagar(),
          ]);
        }
      }
    }
  }
}
