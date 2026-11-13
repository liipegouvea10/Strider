import 'package:supabase_flutter/supabase_flutter.dart';

class PlanoStrider {
  const PlanoStrider({
    this.id = 'basic',
    this.boostRestante = 0,
    this.limiteDuelos = 1,
  });
  final String id;
  final int boostRestante, limiteDuelos;
  bool get pro => ['pro1', 'pro2', 'pro3'].contains(id);
  int get limiteBoost => 0;
  double get multiplicador => 1;
  int get cristaisMensais => switch (id) {
    'pro1' => 1000,
    'pro2' => 3000,
    'pro3' => 6000,
    _ => 0,
  };
  String get nome => id == 'pro3'
      ? 'LEGEND'
      : id == 'pro2'
      ? 'ELITE'
      : id == 'pro1'
      ? 'PRO'
      : 'Básico';
  factory PlanoStrider.fromMap(Map<String, dynamic> data) => PlanoStrider(
    id: data['plan'] as String? ?? 'basic',
    boostRestante: (data['boost_remaining'] as num?)?.toInt() ?? 0,
    limiteDuelos: (data['duel_limit'] as num?)?.toInt() ?? 1,
  );
}

class ServicoCompeticao {
  SupabaseClient get client => Supabase.instance.client;
  Future<Map<String, dynamic>> ler(
    String rpc, [
    Map<String, dynamic> params = const {},
  ]) async {
    final user = client.auth.currentUser?.id;
    if (user == null) throw StateError('Entre na sua conta para continuar.');
    final result = await client
        .rpc(rpc, params: params)
        .timeout(const Duration(seconds: 20));
    if (client.auth.currentUser?.id != user) {
      throw StateError('Sua sessão mudou.');
    }
    return Map<String, dynamic>.from(result as Map);
  }

  Future<PlanoStrider> plano() async =>
      PlanoStrider.fromMap(await ler('strider_entitlements'));
}
