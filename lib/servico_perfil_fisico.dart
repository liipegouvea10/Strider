import 'package:supabase_flutter/supabase_flutter.dart';
import 'modelos/dados_fisicos.dart';
import 'servico_armazenamento.dart';

class ServicoPerfilFisico {
  ServicoPerfilFisico({this.cliente});
  final SupabaseClient? cliente;
  SupabaseClient get client => cliente ?? Supabase.instance.client;
  Future<DadosFisicos?> carregar() async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) return null;
    try {
      final result = await client
          .rpc('strider_get_physical_profile')
          .timeout(const Duration(seconds: 20));
      if (client.auth.currentUser?.id != uid) {
        throw StateError('A conta mudou.');
      }
      final perfil = DadosFisicos.fromMap(result);
      await ServicoArmazenamento.cachePerfilFisico(uid, perfil?.toMap());
      return perfil;
    } catch (_) {
      if (client.auth.currentUser?.id != uid ||
          ServicoArmazenamento.contaAtual != uid) {
        rethrow;
      }
      final cached = DadosFisicos.fromMap(
        (await ServicoArmazenamento.carregarDados())['fisico'],
      );
      if (cached != null) return cached;
      rethrow;
    }
  }

  Future<void> salvar(DadosFisicos perfil) async {
    if (!perfil.valido) throw ArgumentError('Dados físicos inválidos.');
    final uid = client.auth.currentUser?.id;
    if (uid == null) throw StateError('Entre na sua conta.');
    final result = await client
        .rpc(
          'strider_save_physical_profile',
          params: {
            'p_weight': perfil.pesoKg,
            'p_height': perfil.alturaCm,
            'p_age': perfil.idade,
            'p_gender': perfil.genero,
          },
        )
        .timeout(const Duration(seconds: 20));
    if (client.auth.currentUser?.id != uid) throw StateError('A conta mudou.');
    final confirmed = DadosFisicos.fromMap(result);
    if (confirmed == null) throw StateError('Resposta inválida.');
    await ServicoArmazenamento.cachePerfilFisico(uid, confirmed.toMap());
  }
}
