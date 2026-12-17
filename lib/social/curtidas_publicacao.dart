import 'package:strider/l10n/texto_strider.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../servico_feed.dart';
import '../servico_social.dart';
import '../ui/botao_seguir.dart';
import '../ui/strider_ui.dart';
import '../telas/tela_amigos.dart';

Future<void> abrirCurtidas(
  BuildContext context,
  String postId, {
  ServicoFeed? service,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => FractionallySizedBox(
    heightFactor: .82,
    child: CurtidasPublicacao(postId: postId, service: service),
  ),
);

class CurtidasPublicacao extends StatefulWidget {
  const CurtidasPublicacao({super.key, required this.postId, this.service});
  final String postId;
  final ServicoFeed? service;
  @override
  State<CurtidasPublicacao> createState() => _CurtidasPublicacaoState();
}

class _CurtidasPublicacaoState extends State<CurtidasPublicacao> {
  late final service = widget.service ?? ServicoFeed();
  final items = <Map<String, dynamic>>[];
  final busyIds = <String>{};
  Map<String, dynamic>? next;
  int total = 0, version = 0;
  bool loading = false;
  String? error;
  StreamSubscription<void>? sub;
  Timer? debounce;
  @override
  void initState() {
    super.initState();
    load();
    sub = service.observarFeed().listen((_) {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 300), () {
        if (mounted) load();
      });
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    debounce?.cancel();
    super.dispose();
  }

  Future<void> load({bool more = false}) async {
    if (loading && more) return;
    final n = ++version;
    final wanted = items.length;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final rows = more ? [...items] : <Map<String, dynamic>>[];
      Map<String, dynamic>? cursor = more ? next : null;
      int count = 0;
      do {
        final page = await service.pagina('strider_post_likers', {
          'p_post': widget.postId,
          'p_cursor': cursor,
        });
        if (!mounted || n != version) return;
        final ids = rows.map((r) => r['id']).toSet();
        rows.addAll(
          (page['items'] as List? ?? [])
              .map((v) => Map<String, dynamic>.from(v as Map))
              .where((r) => !ids.contains(r['id'])),
        );
        count = (page['total'] as num?)?.toInt() ?? rows.length;
        cursor = page['next_cursor'] == null
            ? null
            : Map<String, dynamic>.from(page['next_cursor'] as Map);
      } while (!more && cursor != null && rows.length < wanted);
      setState(() {
        items
          ..clear()
          ..addAll(rows);
        next = cursor;
        total = count;
      });
    } catch (e) {
      if (mounted && n == version) {
        setState(() {
          items.clear();
          next = null;
          total = 0;
          error = ServicoSocial.erro(e);
        });
      }
    } finally {
      if (mounted && n == version) setState(() => loading = false);
    }
  }

  Future<void> follow(Map<String, dynamic> p) async {
    final id = p['id'] as String;
    if (busyIds.contains(id) || id == service.owner) return;
    setState(() => busyIds.add(id));
    final active = p['following'] != true;
    try {
      if (!active &&
          !await confirmarDeixarDeSeguir(
            context,
            nome: p['name'],
            avatar: p['avatar'],
            moldura: p['frame'],
          )) {
        return;
      }
      if (!mounted) return;
      await service.seguir(id, active);
      if (mounted) {
        setState(() {
          for (final row in items.where((r) => r['id'] == id)) {
            row['following'] = active;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    } finally {
      if (mounted) setState(() => busyIds.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Text(
          'Curtidas ($total)',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      if (loading) const LinearProgressIndicator(),
      Expanded(
        child: RefreshIndicator(
          onRefresh: () => load(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            children: [
              if (error != null)
                TextButton(
                  onPressed: () => load(),
                  child: Text('$error · Tentar novamente'),
                ),
              if (items.isEmpty && !loading && error == null)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: TextoStrider('Nenhuma curtida ainda.'),
                ),
              for (final p in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: PremiumCard(
                    padding: const EdgeInsets.all(12),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: StriderAvatar(
                        avatar: p['avatar'],
                        frameId: p['frame'],
                        prestigio: p['prestige'] ?? 0,
                        radius: 22,
                      ),
                      title: Text(
                        p['name'],
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${p['rank'] ?? 'Aspirante'}',
                        style: const TextStyle(
                          color: StriderUI.primary,
                          fontSize: 11,
                        ),
                      ),
                      trailing: p['id'] == service.owner
                          ? const TextoStrider(
                              'Você',
                              style: TextStyle(fontSize: 12),
                            )
                          : BotaoSeguir(
                              following: p['following'] == true,
                              onTap: busyIds.contains(p['id'])
                                  ? null
                                  : () => follow(p),
                            ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              PerfilCorredor(id: p['id'], service: service),
                        ),
                      ),
                    ),
                  ),
                ),
              if (next != null)
                TextButton(
                  onPressed: loading ? null : () => load(more: true),
                  child: const TextoStrider('Ver mais curtidas'),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}
