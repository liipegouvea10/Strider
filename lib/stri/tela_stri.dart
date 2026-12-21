import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/strider_ui.dart';
import 'guia_strider.dart';
import 'historico_stri.dart';
import 'respostas_stri.dart';

const _mascote = 'assets/stri/stri.png';

class AvatarStri extends StatelessWidget {
  const AvatarStri({super.key, this.tamanho = 34, this.mostrarBorda = true});
  final double tamanho;
  final bool mostrarBorda;

  @override
  Widget build(BuildContext context) => Container(
    width: tamanho,
    height: tamanho,
    padding: const EdgeInsets.all(1),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: mostrarBorda ? Border.all(color: StriderUI.outline) : null,
    ),
    child: ClipOval(
      child: Transform.scale(
        scale: 1.55,
        alignment: const Alignment(-.05, -.55),
        child: Image.asset(
          _mascote,
          fit: BoxFit.cover,
          alignment: const Alignment(-.05, -.9),
          cacheWidth: 150,
          excludeFromSemantics: true,
        ),
      ),
    ),
  );
}

class DicaStri extends StatelessWidget {
  const DicaStri({
    super.key,
    required this.onAbrir,
    required this.onDispensar,
    required this.temSino,
  });
  final VoidCallback onAbrir, onDispensar;
  final bool temSino;

  @override
  Widget build(BuildContext context) {
    const fundo = Color(0xFF153428);
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(13),
      side: SuperficiesSemContorno.de(context)
          ? BorderSide.none
          : const BorderSide(color: Color(0xFF377153)),
    );
    return Align(
      alignment: Alignment.centerRight,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerRight,
        children: [
          Positioned(
            top: -4,
            right: temSino ? 47 : 5,
            child: Transform.rotate(
              angle: .7853981634,
              child: const ColoredBox(
                color: fundo,
                child: SizedBox.square(dimension: 10),
              ),
            ),
          ),
          Material(
            color: fundo,
            shape: forma,
            clipBehavior: Clip.antiAlias,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: InkWell(
                    onTap: onAbrir,
                    child: const Padding(
                      padding: EdgeInsets.fromLTRB(12, 11, 2, 11),
                      child: TextoStrider(
                        'Precisa de ajuda? Fale com o Stri.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFFE9FFF0),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: mensagemStrider(context, 'Dispensar dica do Stri'),
                  onPressed: onDispensar,
                  icon: const Icon(
                    Icons.close,
                    size: 15,
                    color: Color(0xFFB7DCCA),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TelaStri extends StatefulWidget {
  final bool abrirManual;
  const TelaStri({
    super.key,
    required this.contexto,
    required this.conta,
    this.abrirManual = false,
  });
  final String conta;
  final Future<ContextoStri> Function(String pergunta) contexto;

  @override
  State<TelaStri> createState() => _TelaStriState();
}

class _TelaStriState extends State<TelaStri> {
  final _entrada = TextEditingController();
  final _busca = TextEditingController();
  final _scroll = ScrollController();
  final _conversa = <MensagemStri>[];
  late final _historico = HistoricoStri(widget.conta);
  bool _manual = false, _processando = false, _carregando = true;
  String _consulta = '';
  TopicoStri? _passos;
  DestinoStri? _anterior;

  @override
  void initState() {
    super.initState();
    _manual = widget.abrirManual;
    _restaurarConversa();
  }

  Future<void> _restaurarConversa() async {
    try {
      final conversa = await _historico.carregar();
      if (!mounted) return;
      setState(() {
        _conversa.addAll(conversa);
        _anterior = conversa.reversed
            .where((mensagem) => mensagem.resposta.topicos.length == 1)
            .firstOrNull
            ?.resposta
            .topicos
            .single
            .destino;
      });
      if (conversa.isNotEmpty) _irAoFim();
    } catch (_) {
      _avisar('Não foi possível carregar a conversa salva.');
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  void _avisar(String texto) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(texto)));
    }
  }

  Future<void> _apagarConversa() async {
    if (_processando || _carregando) return;
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const TextoStrider('Apagar conversa?'),
        content: const TextoStrider(
          'O histórico deste aparelho será apagado. Você poderá começar um novo tópico com o Stri.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const TextoStrider('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const TextoStrider('Apagar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmou != true) return;
    setState(() => _carregando = true);
    try {
      await _historico.apagar();
      if (!mounted) return;
      setState(() {
        _conversa.clear();
        _entrada.clear();
        _anterior = null;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } catch (_) {
      _avisar('Não foi possível apagar a conversa. Tente novamente.');
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  void dispose() {
    _entrada.dispose();
    _busca.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _perguntar([String? atalho]) async {
    final pergunta = (atalho ?? _entrada.text).trim();
    if (_processando || _carregando || pergunta.isEmpty) return;
    _entrada.clear();
    FocusScope.of(context).unfocus();
    if (normalizarStri(pergunta) == 'manual' ||
        normalizarStri(pergunta) == 'manual do strider') {
      setState(() => _manual = true);
      return;
    }
    setState(() => _processando = true);
    final bloqueada = mensagemBloqueadaStri(pergunta);
    var contexto = const ContextoStri();
    if (!bloqueada) {
      try {
        contexto = await widget.contexto(pergunta);
      } catch (_) {
        // O manual continua disponível quando os dados da conta não abrem.
      }
    }
    if (!mounted) return;
    final candidata = responderStri(pergunta, contexto, anterior: _anterior);
    final resposta = mensagemBloqueadaStri(candidata.texto)
        ? const RespostaStri(
            'Abra o Manual do Strider para consultar esse assunto.',
          )
        : candidata;
    setState(() {
      if (resposta.topicos.length == 1) {
        _anterior = resposta.topicos.single.destino;
      }
      _conversa.add((
        pergunta: resposta.bloqueada ? null : pergunta,
        resposta: resposta,
      ));
      if (_conversa.length > HistoricoStri.limite) _conversa.removeAt(0);
    });
    _irAoFim();
    try {
      await _historico.salvar(_conversa);
    } catch (_) {
      _avisar('Não foi possível salvar a conversa neste aparelho.');
    } finally {
      if (mounted) setState(() => _processando = false);
    }
  }

  void _irAoFim() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final ultimo = _scroll.position.maxScrollExtent;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(ultimo);
      } else {
        _scroll.animateTo(
          ultimo,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _ir(TopicoStri topico) => Navigator.pop(context, topico.destino);

  Widget _acao(String titulo, IconData icone, VoidCallback onTap) =>
      PremiumCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          leading: Icon(icone, color: StriderUI.primary),
          title: TextoStrider(titulo),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );

  Widget _chat() => Column(
    children: [
      Expanded(
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: SizedBox(
                  width: 140,
                  height: 175,
                  child: Image.asset(
                    _mascote,
                    fit: BoxFit.cover,
                    cacheHeight: 450,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const PremiumCard(
              child: TextoStrider(
                'Oi, eu sou o Stri! Quer tirar uma dúvida ou aprender a usar o app?',
              ),
            ),
            const SizedBox(height: 8),
            _acao('Manual do Strider', Icons.menu_book_outlined, () {
              FocusScope.of(context).unfocus();
              setState(() => _manual = true);
            }),
            if (!_carregando && _conversa.isEmpty) ...[
              const SizedBox(height: 8),
              _acao(
                'Qual é meu treino de hoje?',
                Icons.directions_run_outlined,
                () => _perguntar('Qual é meu treino de hoje?'),
              ),
              const SizedBox(height: 8),
              _acao(
                'Minha corrida já sincronizou?',
                Icons.sync,
                () => _perguntar('Minha corrida já sincronizou?'),
              ),
              const SizedBox(height: 8),
              _acao(
                'Quanto falta pra próxima patente?',
                Icons.military_tech_outlined,
                () => _perguntar('Quanto falta pra próxima patente?'),
              ),
            ],
            for (final mensagem in _conversa) ...[
              if (mensagem.pergunta case final texto?)
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.only(top: 14, left: 28),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: StriderUI.surfaceRaised,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(texto),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 9, right: 16),
                child: PremiumCard(
                  padding: const EdgeInsets.all(14),
                  accent: mensagem.resposta.bloqueada
                      ? StriderUI.emphasis
                      : StriderUI.primary,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(mensagem.resposta.texto),
                      ),
                      for (final topico in mensagem.resposta.topicos)
                        TextButton.icon(
                          icon: const Icon(Icons.arrow_forward),
                          onPressed: () => _ir(topico),
                          label: TextoStrider(topico.titulo),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            if (_processando)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextoStrider('Consultando…'),
                ),
              ),
          ],
        ),
      ),
      SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 4, 14, 12),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _entrada,
                enabled: !_carregando,
                maxLines: 2,
                minLines: 1,
                inputFormatters: [LengthLimitingTextInputFormatter(350)],
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _perguntar(),
                decoration: const InputDecoration(
                  hint: TextoStrider('Pergunte sobre o Strider'),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Enviar pergunta',
              onPressed: _processando || _carregando ? null : _perguntar,
              icon: const Icon(Icons.send_rounded),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _guia() {
    final topicos = pesquisarManualStri(_consulta);
    final grupos = topicos.map((t) => t.grupo).toSet();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
          child: TextField(
            controller: _busca,
            onChanged: (texto) => setState(() => _consulta = texto),
            decoration: const InputDecoration(
              labelText: 'Buscar no manual',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              if (topicos.isEmpty)
                const TextoStrider(
                  'Nenhum tópico encontrado. Tente o nome de uma tela.',
                ),
              for (final grupo in grupos) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 7),
                  child: Text(
                    grupo,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                for (final topico in topicos.where((t) => t.grupo == grupo))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: PremiumCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          ListTile(
                            leading: Icon(
                              topico.icone,
                              color: StriderUI.primary,
                            ),
                            title: TextoStrider(topico.titulo),
                            subtitle: const TextoStrider('Abrir tela'),
                            onTap: () => _ir(topico),
                            trailing: IconButton(
                              tooltip: 'Passo a passo: ${topico.titulo}',
                              onPressed: () => setState(
                                () =>
                                    _passos = _passos == topico ? null : topico,
                              ),
                              icon: Icon(
                                _passos == topico
                                    ? Icons.expand_less
                                    : Icons.help_outline,
                              ),
                            ),
                          ),
                          if (_passos == topico)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final (indice, passo)
                                      in topico.passos.indexed)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 7),
                                      child: Text('${indice + 1}. $passo'),
                                    ),
                                  FilledButton(
                                    onPressed: () => _ir(topico),
                                    child: const TextoStrider('Abrir tela'),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope<DestinoStri>(
    canPop: !_manual,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && _manual) setState(() => _manual = false);
    },
    child: Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: _manual
            ? IconButton(
                tooltip: 'Voltar para o chat',
                onPressed: () => setState(() => _manual = false),
                icon: const Icon(Icons.arrow_back),
              )
            : null,
        title: TextoStrider(_manual ? 'Manual do Strider' : 'Fale com o Stri'),
        actions: [
          if (_manual)
            const Padding(
              padding: EdgeInsets.only(right: 14),
              child: Center(child: AvatarStri()),
            )
          else ...[
            IconButton(
              tooltip: 'Apagar conversa e começar novo tópico',
              onPressed: _conversa.isEmpty || _processando || _carregando
                  ? null
                  : _apagarConversa,
              icon: const Icon(Icons.delete_outline),
            ),
            IconButton(
              tooltip: 'Fechar chat',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ],
        ],
      ),
      body: _manual ? _guia() : _chat(),
    ),
  );
}
