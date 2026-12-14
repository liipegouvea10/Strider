import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../ui/strider_ui.dart';
import '../ui/lotacao_clan.dart';

class GestaoClan extends StatelessWidget {
  const GestaoClan({
    super.key,
    required this.requests,
    required this.invites,
    required this.full,
    required this.busy,
    required this.onReview,
    required this.onProfile,
  });
  final List<Map<String, dynamic>> requests, invites;
  final bool full, busy;
  final void Function(String, bool) onReview;
  final ValueChanged<String> onProfile;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 24),
      Text(
        'Solicitações Recebidas (${requests.length})',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      if (requests.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: TextoStrider('Nenhuma solicitação pendente.'),
        ),
      for (final r in requests)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: PremiumCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: StriderAvatar(
                    avatar: r['avatar'],
                    frameId: r['frame'],
                    prestigio: r['prestige'] ?? 0,
                    radius: 22,
                  ),
                  title: Text(r['name']),
                  onTap: () => onProfile(r['user_id']),
                ),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: busy || full
                            ? null
                            : () => onReview(r['id'], true),
                        child: const TextoStrider('Aceitar'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: busy ? null : () => onReview(r['id'], false),
                        child: const TextoStrider('Recusar'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      if (full && requests.isNotEmpty)
        const Text(
          avisoClanLotado,
          style: TextStyle(fontSize: 12, color: StriderUI.emphasis),
        ),
      const SizedBox(height: 20),
      TextoStrider(
        'Convites Enviados',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      if (invites.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: TextoStrider('Nenhum convite enviado.'),
        ),
      for (final i in invites)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: PremiumCard(
            padding: const EdgeInsets.all(12),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: StriderAvatar(
                avatar: i['avatar'],
                frameId: i['frame'],
                prestigio: i['prestige'] ?? 0,
                radius: 22,
              ),
              title: Text(i['name']),
              subtitle: Text(
                i['status'] == 'accepted'
                    ? 'Aceito (Entrou no clã)'
                    : i['status'] == 'declined'
                    ? 'Recusado'
                    : 'Aguardando resposta',
                style: TextStyle(
                  color: i['status'] == 'accepted'
                      ? StriderUI.primary
                      : StriderUI.emphasis,
                ),
              ),
              onTap: () => onProfile(i['recipient']),
            ),
          ),
        ),
    ],
  );
}
