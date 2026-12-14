import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../servico_feed.dart';
import '../servico_social.dart';
import '../ui/strider_ui.dart';

class ContasBloqueadas extends StatefulWidget {
  const ContasBloqueadas({super.key});
  @override
  State<ContasBloqueadas> createState() => _ContasBloqueadasState();
}

class _ContasBloqueadasState extends State<ContasBloqueadas> {
  late final service = ServicoFeed();
  List<Map<String, dynamic>>? items;
  String? erro;
  final ocupados = <String>{};
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final p = await service.pagina('strider_blocked_accounts');
      if (mounted) {
        setState(() {
          items = itensFeed(p);
          erro = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => erro = ServicoSocial.erro(e));
    }
  }

  Future<void> liberar(String id) async {
    if (ocupados.contains(id)) return;
    setState(() => ocupados.add(id));
    try {
      await service.chamar('strider_block_user', {
        'p_target': id,
        'p_block': false,
      });
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    } finally {
      if (mounted) setState(() => ocupados.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const TextoStrider('Contas bloqueadas')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (items == null && erro == null) const LinearProgressIndicator(),
        if (erro != null)
          TextButton(onPressed: load, child: Text('$erro · Tentar novamente')),
        if (items?.isEmpty == true)
          const TextoStrider('Nenhuma conta bloqueada.'),
        for (final p in items ?? <Map<String, dynamic>>[])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PremiumCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  StriderAvatar(
                    avatar: p['avatar'],
                    frameId: p['frame'],
                    radius: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(p['name'])),
                  TextButton(
                    onPressed: ocupados.contains(p['id'])
                        ? null
                        : () => liberar(p['id']),
                    child: const TextoStrider('Desbloquear'),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
