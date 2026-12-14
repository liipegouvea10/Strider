import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../servico_feed.dart';

enum AbaSocial {
  feed(1),
  duelos(2),
  clas(4);

  const AbaSocial(this.indice);
  final int indice;
}

typedef MarcaAba = ({DateTime data, String id});
typedef NovidadesAba = ({int total, MarcaAba? ultima});

class ServicoContadoresAbas {
  ServicoContadoresAbas(this._rede);

  final ServicoFeed _rede;

  DateTime? get inicioConta =>
      DateTime.tryParse(_rede.client.auth.currentUser?.createdAt ?? '');

  Future<NovidadesAba> consultar(AbaSocial aba, MarcaAba? vista) async {
    _rede.conferir();
    final client = _rede.client;
    final usuario = _rede.owner!;
    var query = switch (aba) {
      AbaSocial.feed =>
        client
            .from('strider_posts')
            .select('id,created_at')
            .eq('visibility', 'public')
            .neq('user_id', usuario),
      AbaSocial.duelos =>
        client
            .from('strider_notifications')
            .select('id,created_at,strider_duels!inner(status,ends_at)')
            .eq('recipient', usuario)
            .eq('kind', 'duel_invite')
            .eq('strider_duels.status', 'open')
            .gt(
              'strider_duels.ends_at',
              DateTime.now().toUtc().toIso8601String(),
            ),
      AbaSocial.clas =>
        client
            .from('strider_clan_messages')
            .select('id,created_at')
            .neq('sender_id', usuario),
    };
    final desde = (vista?.data ?? inicioConta)?.toUtc().toIso8601String();
    if (desde != null) {
      query = vista == null
          ? query.gte('created_at', desde)
          : query.or(
              'created_at.gt.$desde,and(created_at.eq.$desde,id.gt.${vista.id})',
            );
    }
    final resposta = await query
        .order('created_at')
        .order('id')
        .limit(1)
        .count(CountOption.exact)
        .timeout(const Duration(seconds: 25));
    _rede.conferir();
    final linha = resposta.data.firstOrNull;
    final data = DateTime.tryParse(linha?['created_at'] as String? ?? '');
    final id = linha?['id'];
    return (
      total: resposta.count,
      ultima: data != null && id is String ? (data: data, id: id) : null,
    );
  }

  Stream<AbaSocial?> observar() {
    final client = _rede.client;
    final canal = client.channel(
      'abas-${DateTime.now().microsecondsSinceEpoch}',
    );
    late final StreamController<AbaSocial?> eventos;
    void emitir(AbaSocial? aba) {
      if (!eventos.isClosed && _rede.owner == client.auth.currentUser?.id) {
        eventos.add(aba);
      }
    }

    eventos = StreamController<AbaSocial?>(
      onListen: () {
        const tabelas = {
          'strider_posts': AbaSocial.feed,
          'strider_blocks': AbaSocial.feed,
          'strider_notifications': AbaSocial.duelos,
          'strider_duels': AbaSocial.duelos,
          'strider_clan_members': AbaSocial.clas,
          'strider_clan_messages': AbaSocial.clas,
        };
        for (final tabela in tabelas.entries) {
          canal.onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: tabela.key,
            filter: tabela.key == 'strider_notifications'
                ? PostgresChangeFilter(
                    type: PostgresChangeFilterType.eq,
                    column: 'recipient',
                    value: _rede.owner,
                  )
                : null,
            callback: (_) => emitir(tabela.value),
          );
        }
        canal.subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed) emitir(null);
        });
      },
      onCancel: () async {
        await client.removeChannel(canal);
      },
    );
    return eventos.stream;
  }
}
