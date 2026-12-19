import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../conquistas_recentes.dart';
import 'feedback_strider.dart';
import 'strider_ui.dart';
import 'arte_trofeu.dart';
import 'moldura_premium.dart';

class CelebracaoTrofeus extends StatefulWidget {
  const CelebracaoTrofeus({super.key, required this.trofeus});
  final List<Map<String, dynamic>> trofeus;
  @override
  State<CelebracaoTrofeus> createState() => _CelebracaoTrofeusState();
}

class _CelebracaoTrofeusState extends State<CelebracaoTrofeus> {
  int _index = 0;
  @override
  Widget build(BuildContext context) {
    final item = widget.trofeus[_index];
    return AlertDialog(
      title: Text(
        item['frame'] is String
            ? 'Nova Moldura Conquistada!'
            : 'Novo Troféu Conquistado!',
        textAlign: TextAlign.center,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SurgirStrider(
              key: ValueKey(item['id']),
              child: item['frame'] is String
                  ? MolduraPremium(
                      id: item['frame'],
                      radius: 50,
                      child: const Icon(Icons.directions_run, size: 33),
                    )
                  : ArteTrofeu(
                      id: item['id'] is String ? item['id'] as String : null,
                      altura: 100,
                      conquistado: true,
                      celebrar: true,
                    ),
            ),
            const SizedBox(height: 16),
            Text(
              item['title'] as String? ?? 'Nova conquista',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 22),
            ),
            if (item['description'] is String) ...[
              const SizedBox(height: 10),
              Text(item['description'] as String, textAlign: TextAlign.center),
            ],
            if (widget.trofeus.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text('${_index + 1} de ${widget.trofeus.length}'),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const TextoStrider('Fechar'),
        ),
        FilledButton(
          onPressed: () {
            if (_index + 1 < widget.trofeus.length) {
              setState(() => _index++);
            } else {
              Navigator.pop(context);
            }
          },
          child: Text(
            _index + 1 < widget.trofeus.length ? 'Próximo' : 'Continuar',
          ),
        ),
      ],
    );
  }
}

class PainelConquistasRecentes extends StatelessWidget {
  const PainelConquistasRecentes({
    super.key,
    required this.registro,
    required this.onAbrir,
  });
  final ConquistasRecentes registro;
  final VoidCallback onAbrir;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: registro,
    builder: (context, _) {
      final items = registro.recentes.take(3).toList();
      if (items.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: PremiumCard(
          accent: StriderUI.emphasis,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TextoStrider(
                'CONQUISTAS RECENTES',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
              ),
              for (final item in items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.emoji_events_outlined,
                    color: StriderUI.emphasis,
                  ),
                  title: Text(
                    item['title'] as String? ?? 'Nova conquista',
                    style: const TextStyle(fontSize: 13),
                  ),
                  trailing: const TextoStrider(
                    'NOVO',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 9,
                      color: StriderUI.emphasis,
                    ),
                  ),
                  onTap: onAbrir,
                ),
            ],
          ),
        ),
      );
    },
  );
}
