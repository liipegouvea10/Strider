import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strider/l10n/texto_strider.dart';

import '../servico_feed.dart';
import '../servico_social.dart';
import '../ui/feedback_strider.dart';

bool dueloConcluido(Map<String, dynamic> duelo) =>
    duelo['status'] == 'finished' || duelo['status'] == 'draw';

bool podeOcultarDuelo(Map<String, dynamic> duelo) =>
    dueloConcluido(duelo) ||
    duelo['status'] == 'cancelled' ||
    (duelo['status'] == 'open' && duelo['opponent_id'] == null);

String _prefixo(String conta) => 'strider.duelos_ocultos.$conta.';

Future<Set<String>> duelosOcultosNesteAparelho(String conta) async {
  final prefs = await SharedPreferences.getInstance();
  final prefixo = _prefixo(conta);
  return prefs
      .getKeys()
      .where(
        (chave) => chave.startsWith(prefixo) && prefs.getBool(chave) == true,
      )
      .map((chave) => chave.substring(prefixo.length))
      .toSet();
}

class DueloDeslizavel extends StatefulWidget {
  const DueloDeslizavel({
    super.key,
    required this.duelo,
    required this.conta,
    required this.child,
    required this.onExcluido,
    this.service,
  });

  final Map<String, dynamic> duelo;
  final String? conta;
  final Widget child;
  final VoidCallback onExcluido;
  final ServicoFeed? service;

  @override
  State<DueloDeslizavel> createState() => _DueloDeslizavelState();
}

class _DueloDeslizavelState extends State<DueloDeslizavel> {
  static const _largura = 62.0;
  double _deslocamento = 0;
  bool _arrastando = false, _ocupado = false;

  void _encerrarGesto({bool cancelar = false}) => setState(() {
    _arrastando = false;
    _deslocamento = !cancelar && _deslocamento >= _largura / 2 ? _largura : 0;
  });

  Future<void> _excluir() async {
    if (_ocupado) return;
    final conta = widget.conta;
    final id = widget.duelo['id'];
    if (conta == null || id is! String) return;
    setState(() => _ocupado = true);
    try {
      final concluido = dueloConcluido(widget.duelo);
      final convite =
          widget.duelo['status'] == 'open' &&
          widget.duelo['invited_user'] != null &&
          widget.duelo['creator_id'] == conta;
      final confirmou = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: TextoStrider(convite ? 'Excluir convite' : 'Excluir duelo'),
          content: TextoStrider(
            concluido
                ? 'O duelo sai da sua lista neste aparelho. O resultado continua no histórico esportivo.'
                : convite
                ? 'O convite será cancelado e removido da sua lista.'
                : 'Tem certeza que deseja excluir este duelo?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const TextoStrider('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
              child: const TextoStrider('Excluir'),
            ),
          ],
        ),
      );
      if (confirmou != true || !mounted || conta != widget.conta) return;
      if (concluido) {
        final prefs = await SharedPreferences.getInstance();
        if (!await prefs.setBool('${_prefixo(conta)}$id', true)) {
          throw StateError('Não foi possível excluir o duelo da sua lista.');
        }
      } else {
        await (widget.service ?? ServicoFeed()).chamar('strider_hide_duel', {
          'p_duel': id,
        });
      }
      if (mounted && conta == widget.conta) widget.onExcluido();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ServicoSocial.erro(e))));
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.conta == null || !podeOcultarDuelo(widget.duelo)) {
      return widget.child;
    }
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: mensagemStrider(context, 'Excluir duelo')):
            _excluir,
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: !_ocupado
            ? (_) => setState(() => _arrastando = true)
            : null,
        onHorizontalDragUpdate: !_ocupado
            ? (d) => setState(() {
                _deslocamento = (_deslocamento - d.delta.dx).clamp(0, _largura);
              })
            : null,
        onHorizontalDragEnd: !_ocupado ? (_) => _encerrarGesto() : null,
        onHorizontalDragCancel: !_ocupado
            ? () => _encerrarGesto(cancelar: true)
            : null,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              if (_deslocamento > 0)
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: _largura,
                  child: Material(
                    color: const Color(0xFF40181C),
                    child: IconButton(
                      tooltip: mensagemStrider(context, 'Excluir duelo'),
                      onPressed: _ocupado ? null : _excluir,
                      color: Colors.redAccent,
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ),
                ),
              AnimatedContainer(
                duration: _arrastando || reduzirAnimacoes(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                transform: Matrix4.translationValues(-_deslocamento, 0, 0),
                child: widget.child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
