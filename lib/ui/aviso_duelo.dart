import 'package:flutter/material.dart';
import '../l10n/texto_strider.dart';
import '../telas/tela_planos.dart';
import 'cores_strider.dart';

class AvisoDuelo extends StatelessWidget {
  const AvisoDuelo(this.mensagem, {super.key});
  final String mensagem;
  bool get limite => mensagem.toLowerCase().contains('limite de duelos');
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        liveRegion: true,
        child: TextoStrider(
          mensagem,
          style: const TextStyle(color: Color(0xFFFF7373), height: 1.5),
        ),
      ),
      if (limite) ...[
        const SizedBox(height: 12),
        const TextoStrider(
          'Mais duelos com os planos PRO. Conheça os benefícios.',
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: verdeStrider,
            foregroundColor: Colors.black,
          ),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const TelaPlanos()),
          ),
          icon: const Icon(Icons.workspace_premium_outlined),
          label: const TextoStrider('Conhecer planos PRO'),
        ),
      ],
    ],
  );
}
