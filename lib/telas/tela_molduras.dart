import 'package:flutter/material.dart';
import '../servico_armazenamento.dart';
import '../servico_social.dart';
import '../servico_competicao.dart';
import 'tela_planos.dart';
import '../ui/moldura_premium.dart';
import '../ui/strider_ui.dart';

class TelaMolduras extends StatefulWidget {
  const TelaMolduras({super.key});
  @override
  State<TelaMolduras> createState() => _TelaMoldurasState();
}

class _TelaMoldurasState extends State<TelaMolduras> {
  Map<String, dynamic>? _dados;
  String? _selecionada;
  String? _erro;
  bool _busy = false;
  PlanoStrider _plano = const PlanoStrider();
  final _scroll = ScrollController();
  late final String _conta;

  @override
  void initState() {
    super.initState();
    _conta = ServicoArmazenamento.contaAtual;
    _carregar();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _experimentar(String id) {
    setState(() => _selecionada = id);
    if (!_scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _carregar() async {
    try {
      if (_conta != 'visitante') {
        try {
          _plano = await ServicoCompeticao().plano();
          final catalogo = await ServicoSocial.instance.client
              .from('strider_frame_catalog')
              .select('id,price');
          for (final item in catalogo) {
            final id = item['id'] as String;
            final price = (item['price'] as num).toInt();
            if (ServicoArmazenamento.precosMolduras.containsKey(id) &&
                price >= 0) {
              ServicoArmazenamento.catalogoPrecos[id] = price;
            }
          }
        } catch (_) {
          /* Mantém a última informação confirmada nesta tela. */
        }
      }
      final dados = await ServicoArmazenamento.carregarDados();
      if (!mounted || ServicoArmazenamento.contaAtual != _conta) return;
      setState(() {
        _dados = dados;
        _selecionada ??= EstiloMoldura.obter(
          dados['molduraEquipada'] as String?,
        ).id;
        _erro = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _erro = 'Não foi possível carregar seu inventário.');
      }
    }
  }

  Future<void> _equipar() async {
    if (_busy || _selecionada == null) return;
    final id = _selecionada!;
    setState(() => _busy = true);
    try {
      if (ServicoArmazenamento.contaAtual != _conta) {
        throw StateError('Sua conta mudou.');
      }
      if (id == 'Imortal' || id.startsWith('PRO') || _plano.id == 'pro3') {
        await ServicoArmazenamento.sincronizar();
        await ServicoSocial.instance.client.rpc(
          'strider_equip_frame',
          params: {'p_frame': id},
        );
        await ServicoArmazenamento.sincronizar();
        await _carregar();
        return;
      }
      final d = await ServicoArmazenamento.carregarDados();
      if (ServicoArmazenamento.contaAtual != _conta) {
        throw StateError('Sua conta mudou.');
      }
      final frames = List<String>.from(d['moldurasCompradas'] as List);
      if (!frames.contains(id)) frames.add(id);
      await ServicoArmazenamento.salvarDados(
        moedas: d['moedas'],
        nivel: d['nivel'],
        xp: d['xp'],
        kmTotal: d['kmTotal'],
        corridas: d['corridas'],
        nome: d['nome'],
        avatar: d['avatar'],
        molduraEquipada: id,
        moldurasCompradas: frames,
      );
      await ServicoArmazenamento.sincronizar();
      await _carregar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
      await _carregar();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _dados;
    final selected = EstiloMoldura.obter(_selecionada);
    final owns =
        d != null &&
        ((d['moldurasCompradas'] as List).contains(selected.id) ||
            (_plano.id == 'pro3' &&
                selected.id != 'Imortal' &&
                !selected.id.startsWith('PRO')));
    final isPro = selected.id.startsWith('PRO');
    final lockedImmortal =
        selected.id == 'Imortal' &&
        ((d?['prestigio'] as num?)?.toInt() ?? 0) < 5;
    final permitted = switch (selected.id) {
      'PRO3' => _plano.id == 'pro3',
      'PRO2' => ['pro2', 'pro3'].contains(_plano.id),
      _ => _plano.pro,
    };
    final needsPlan = isPro && !permitted;
    final equipped = d?['molduraEquipada'] == selected.id && !needsPlan;
    final price = ServicoArmazenamento.catalogoPrecos[selected.id] ?? 0;
    final enough = d != null && ((d['crystals'] as num? ?? 0).toInt()) >= price;
    return Scaffold(
      appBar: AppBar(title: const Text('Molduras e inventário')),
      body: d == null
          ? Center(
              child: _erro == null
                  ? const CircularProgressIndicator()
                  : TextButton(
                      onPressed: _carregar,
                      child: Text('$_erro Tentar novamente'),
                    ),
            )
          : ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 36),
              children: [
                const Text(
                  'SUA MARCA.\nSEU LEGADO.',
                  style: TextStyle(
                    fontSize: 32,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.toll, color: StriderUI.amber, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${d['crystals'] ?? 0} cristais',
                        style: const TextStyle(
                          color: StriderUI.amber,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${(d['moldurasCompradas'] as List).length} / ${EstiloMoldura.catalogo.length}',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                PremiumCard(
                  accent: selected.cores.first,
                  child: Column(
                    children: [
                      const Text(
                        'PRÉVIA NO SEU PERFIL',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 10,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Semantics(
                        label: 'Prévia: ${selected.nome}',
                        image: true,
                        child: StriderAvatar(
                          avatar: d['avatar'] as String,
                          prestigio: (d['prestigio'] as num?)?.toInt() ?? 0,
                          radius: 62,
                          frameId: selected.id,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        selected.nome,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 21,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        selected.descricao,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed:
                              _busy ||
                                  equipped ||
                                  lockedImmortal ||
                                  (!isPro && !owns && !enough)
                              ? null
                              : needsPlan
                              ? () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => const TelaPlanos(),
                                    ),
                                  );
                                  if (mounted) await _carregar();
                                }
                              : _equipar,
                          child: Text(
                            lockedImmortal
                                ? 'EXIGE PRESTÍGIO 5'
                                : _busy
                                ? 'SALVANDO…'
                                : needsPlan
                                ? 'CONHECER PLANOS PRO'
                                : equipped
                                ? 'EM USO'
                                : owns || isPro
                                ? 'EQUIPAR MOLDURA'
                                : 'ADQUIRIR E EQUIPAR · $price 🪙',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      if (!isPro && !owns && !enough) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Faltam ${price - ((d['crystals'] as num? ?? 0).toInt())} cristais. Obtenha cristais na loja.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: StriderUI.amber,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'COLEÇÃO STRIDER',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Toque para experimentar. Sua foto permanece a mesma.',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
                const SizedBox(height: 18),
                LayoutBuilder(
                  builder: (context, box) {
                    final columns = box.maxWidth >= 600
                        ? 3
                        : box.maxWidth >= 300 &&
                              MediaQuery.textScalerOf(context).scale(12) <= 16
                        ? 2
                        : 1;
                    final width = (box.maxWidth - (columns - 1) * 12) / columns;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: EstiloMoldura.catalogo.map((e) {
                        final owned = (d['moldurasCompradas'] as List).contains(
                          e.id,
                        );
                        final active = d['molduraEquipada'] == e.id;
                        final chosen = selected.id == e.id;
                        return SizedBox(
                          width: width,
                          child: Semantics(
                            selected: chosen,
                            button: true,
                            label: e.nome,
                            child: Material(
                              color: StriderUI.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(22),
                                side: BorderSide(
                                  color: chosen
                                      ? e.cores.first
                                      : Colors.white12,
                                  width: chosen ? 1.5 : 1,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: _busy ? null : () => _experimentar(e.id),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    children: [
                                      StriderAvatar(
                                        avatar: d['avatar'] as String,
                                        prestigio:
                                            (d['prestigio'] as num?)?.toInt() ??
                                            0,
                                        radius: 38,
                                        frameId: e.id,
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        e.nome,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        e.id == 'Imortal'
                                            ? 'EXCLUSIVA PRESTÍGIO 5'
                                            : e.id.startsWith('PRO')
                                            ? 'EXCLUSIVA ${e.id == 'PRO1'
                                                  ? 'PRO'
                                                  : e.id == 'PRO2'
                                                  ? 'ELITE'
                                                  : 'LEGEND'}'
                                            : active
                                            ? 'EM USO'
                                            : _plano.id == 'pro3' &&
                                                  !e.id.startsWith('PRO')
                                            ? 'INCLUSO NO LEGEND'
                                            : owned
                                            ? 'NO INVENTÁRIO'
                                            : '${ServicoArmazenamento.catalogoPrecos[e.id] ?? 0} 🪙',
                                        style: TextStyle(
                                          color: owned
                                              ? StriderUI.green
                                              : StriderUI.amber,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
    );
  }
}
