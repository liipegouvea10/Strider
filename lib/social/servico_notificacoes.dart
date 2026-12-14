import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../servico_feed.dart';

class ServicoNotificacoes {
  ServicoNotificacoes({ServicoFeed? rede}) : rede = rede ?? ServicoFeed();
  final ServicoFeed rede;
  Future<Map<String, dynamic>> listar({
    String filtro = 'all',
    int offset = 0,
  }) => rede.pagina('strider_notification_list', {
    'p_filter': filtro,
    'p_offset': offset,
  });
  Future<void> ler({String? id, DateTime? antes}) async =>
      rede.chamar('strider_notification_read', {
        'p_id': id,
        if (antes != null) 'p_before': antes.toUtc().toIso8601String(),
      });
  Stream<void> observar() {
    late StreamController<void> events;
    final channel = rede.client.channel(
      'notificacoes-${DateTime.now().microsecondsSinceEpoch}',
    );
    events = StreamController<void>(
      onListen: () {
        channel
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'strider_notifications',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'recipient',
                value: rede.owner,
              ),
              callback: (_) {
                if (!events.isClosed &&
                    rede.owner == rede.client.auth.currentUser?.id) {
                  events.add(null);
                }
              },
            )
            .subscribe();
      },
      onCancel: () async {
        await rede.client.removeChannel(channel);
      },
    );
    return events.stream;
  }
}

String mensagemNotificacao(Map<String, dynamic> n) {
  final nome = '@${n['name'] ?? 'Corredor'}';
  return switch (n['kind']) {
    'follow' => '$nome começou a seguir você.',
    'run' =>
      '$nome concluiu uma corrida de ${(n['km'] as num? ?? 0).toStringAsFixed(2).replaceAll('.', ',')} km.',
    'arena' => '$nome está procurando alguém para duelar (1x1).',
    'duel_accepted' => '$nome aceitou um duelo!',
    'training_due' =>
      '${n['training_title'] ?? 'Treino'} na sua planilha hoje.',
    'training_missed' =>
      '${n['training_title'] ?? 'Treino'} ficou pendente. Veja suas opções na planilha.',
    'duel_invite' => '$nome convidou você para um duelo 1x1!',
    'contact_joined' =>
      'Seu contato ${n['name'] ?? 'corredor'} entrou para o Strider.',
    _ => 'Nova atividade na sua rede.',
  };
}

String tempoNotificacao(String data, {DateTime? agora}) {
  final when = DateTime.tryParse(data);
  if (when == null) return '';
  final delta = (agora ?? DateTime.now()).difference(when);
  if (delta.inMinutes < 1) return 'agora mesmo';
  if (delta.inMinutes < 60) return 'há ${delta.inMinutes} min';
  if (delta.inHours < 24) return 'há ${delta.inHours} h';
  return 'há ${delta.inDays} dias';
}
