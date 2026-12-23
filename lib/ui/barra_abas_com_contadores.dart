import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../social/servico_contadores_abas.dart';
import 'strider_bottom_bar.dart';

class BarraAbasComContadores extends StatefulWidget {
  const BarraAbasComContadores({
    super.key,
    required this.conta,
    required this.servico,
    required this.clasAbertos,
    required this.indice,
    required this.onSelecionar,
  });

  final String conta;
  final ServicoContadoresAbas servico;
  final ValueListenable<bool> clasAbertos;
  final int indice;
  final ValueChanged<int> onSelecionar;

  @override
  State<BarraAbasComContadores> createState() => _BarraAbasComContadoresState();
}

class _BarraAbasComContadoresState extends State<BarraAbasComContadores> {
  final _lidas = <AbaSocial, MarcaAba>{};
  final _novidades = <AbaSocial, NovidadesAba>{};
  final _pendentes = <AbaSocial>{};
  final _emCurso = <AbaSocial>{};
  SharedPreferences? _prefs;
  StreamSubscription<AbaSocial?>? _eventos;
  Timer? _debounce, _verificacao;
  late final AppLifecycleListener _ciclo;
  bool _pronto = false, _ativo = true;

  String _chave(AbaSocial aba) =>
      'strider.nav_seen.${widget.conta}.${aba.name}';

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(
      onStateChange: (estado) {
        _ativo = estado == AppLifecycleState.resumed;
        if (_ativo) _agendar();
      },
    );
    widget.clasAbertos.addListener(_mudouAreaClas);
    _iniciar();
  }

  Future<void> _iniciar() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      for (final aba in AbaSocial.values) {
        final partes = _prefs?.getString(_chave(aba))?.split('|');
        if (partes?.length != 2) continue;
        final data = DateTime.tryParse(partes!.first);
        if (data != null) _lidas[aba] = (data: data, id: partes.last);
      }
    } catch (_) {
      // Os indicadores continuam funcionando em memória nesta sessão.
    }
    if (!mounted) return;
    _pronto = true;
    _eventos = widget.servico.observar().listen(_agendar);
    _verificacao = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _agendar(),
    );
    _agendar();
  }

  void _agendar([AbaSocial? aba]) {
    _pendentes.addAll(aba == null ? AbaSocial.values : [aba]);
    if (!_ativo || !_pronto || _debounce?.isActive == true) return;
    _debounce = Timer(const Duration(milliseconds: 200), () {
      if (!_ativo || !mounted) return;
      for (final destino in _pendentes.toList()) {
        if (!_emCurso.contains(destino)) unawaited(_atualizar(destino));
      }
    });
  }

  @override
  void didUpdateWidget(covariant BarraAbasComContadores oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.clasAbertos != oldWidget.clasAbertos) {
      oldWidget.clasAbertos.removeListener(_mudouAreaClas);
      widget.clasAbertos.addListener(_mudouAreaClas);
    }
    if (widget.indice == oldWidget.indice) return;
    for (final aba in AbaSocial.values) {
      if (aba != AbaSocial.clas && aba.indice == widget.indice) {
        _marcarAberta(aba);
        break;
      }
    }
  }

  void _mudouAreaClas() {
    if (widget.clasAbertos.value) {
      setState(() => _marcarAberta(AbaSocial.clas));
    }
  }

  void _marcarAberta(AbaSocial aba) {
    if (_novidades.remove(aba)?.ultima case final ultima?) {
      _registrar(aba, ultima);
    }
    _agendar(aba);
  }

  Future<void> _atualizar(AbaSocial aba) async {
    _pendentes.remove(aba);
    _emCurso.add(aba);
    final vista = _lidas[aba];
    try {
      final novas = await widget.servico.consultar(aba, vista);
      if (!mounted || _lidas[aba] != vista) return;
      final aberta =
          _ativo &&
          (aba == AbaSocial.clas
              ? widget.clasAbertos.value
              : widget.indice == aba.indice &&
                    (ModalRoute.of(context)?.isCurrent ?? true));
      if (aberta) {
        if (novas.ultima case final ultima?) _registrar(aba, ultima);
        if (_novidades.containsKey(aba)) {
          setState(() => _novidades.remove(aba));
        }
      } else if (novas != _novidades[aba]) {
        setState(() => _novidades[aba] = novas);
      }
    } catch (_) {
      // O último total conhecido permanece disponível enquanto estiver offline.
    } finally {
      _emCurso.remove(aba);
      if (mounted && _pendentes.contains(aba)) _agendar(aba);
    }
  }

  void _registrar(AbaSocial aba, MarcaAba marca) {
    _lidas[aba] = marca;
    final prefs = _prefs;
    if (prefs == null) return;
    unawaited(
      prefs
          .setString(
            _chave(aba),
            '${marca.data.toUtc().toIso8601String()}|${marca.id}',
          )
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  @override
  void dispose() {
    widget.clasAbertos.removeListener(_mudouAreaClas);
    _eventos?.cancel();
    _debounce?.cancel();
    _verificacao?.cancel();
    _ciclo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StriderBottomBar(
    selectedIndex: widget.indice,
    onDestinationSelected: widget.onSelecionar,
    contadores: {
      for (final entrada in _novidades.entries)
        if (entrada.key == AbaSocial.clas ||
            entrada.key.indice != widget.indice)
          entrada.key.indice: entrada.value.total,
    },
  );
}
