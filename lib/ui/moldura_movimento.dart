part of 'moldura_premium.dart';

class PreferenciaMovimentoMolduras {
  static const chave = 'strider.animated_profile_frames';
  static final _atual = ValueNotifier(true);
  static ValueListenable<bool> get atual => _atual;

  static Future<void> carregar() async {
    final prefs = await SharedPreferences.getInstance();
    _atual.value = prefs.getBool(chave) ?? true;
  }

  static Future<bool> selecionar(bool animada) async {
    final prefs = await SharedPreferences.getInstance();
    final salvo = await prefs.setBool(chave, animada);
    if (salvo) _atual.value = animada;
    return salvo;
  }
}

class AmbienteMolduras extends StatefulWidget {
  const AmbienteMolduras({super.key, required this.child});

  final Widget child;

  @override
  State<AmbienteMolduras> createState() => _AmbienteMoldurasState();
}

class _AmbienteMoldurasState extends State<AmbienteMolduras> {
  final _RelogioMolduras _relogio = _RelogioMolduras();
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    _relogio.atualizarCiclo(WidgetsBinding.instance.lifecycleState);
    _ciclo = AppLifecycleListener(onStateChange: _relogio.atualizarCiclo);
  }

  @override
  void dispose() {
    _ciclo.dispose();
    _relogio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _EscopoMolduras(relogio: _relogio, child: widget.child);
}

class _EscopoMolduras extends InheritedWidget {
  const _EscopoMolduras({required this.relogio, required super.child});

  final _RelogioMolduras relogio;

  @override
  bool updateShouldNotify(_EscopoMolduras oldWidget) =>
      relogio != oldWidget.relogio;
}

class _RelogioMolduras extends ChangeNotifier {
  late final Ticker _ticker = Ticker(_atualizar);
  bool _visivel = false;
  int _quadro = 0;
  int _quadroInicial = 0;
  static const _fps = 24;
  static const _quadrosPorCiclo = 4 * _fps;

  double get fase => (_quadro % _quadrosPorCiclo) / _quadrosPorCiclo;

  void atualizarCiclo(AppLifecycleState? estado) {
    _visivel = estado == AppLifecycleState.resumed;
    _sincronizar();
  }

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _sincronizar();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    _sincronizar();
  }

  void _sincronizar() {
    final rodar = _visivel && hasListeners;
    if (rodar == _ticker.isActive) return;
    if (rodar) {
      _quadroInicial = _quadro;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  void _atualizar(Duration tempo) {
    final quadro = _quadroInicial + tempo.inMicroseconds * _fps ~/ 1000000;
    if (quadro == _quadro) return;
    _quadro = quadro;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
