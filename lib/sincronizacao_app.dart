import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'servico_armazenamento.dart';
import 'servico_assinatura.dart';

/// Tenta ao iniciar, ao autenticar, após salvar e a cada 30 s em primeiro plano.
class SincronizacaoApp extends StatefulWidget {
  final Widget child;
  const SincronizacaoApp({super.key, required this.child});
  @override
  State<SincronizacaoApp> createState() => _SincronizacaoAppState();
}

class _SincronizacaoAppState extends State<SincronizacaoApp>
    with WidgetsBindingObserver {
  Timer? _timer;
  StreamSubscription<AuthState>? _auth;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ServicoArmazenamento.aoSalvar = _solicitar;
    _auth = Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      _solicitar();
      _identificarCompras();
    });
    _ativar();
    _identificarCompras();
  }

  void _identificarCompras() {
    unawaited(
      GatewayRevenueCat.instance.sincronizarIdentidade().catchError((Object _) {
        // Falha de compras não impede autenticação, GPS ou sincronização local.
      }),
    );
  }

  void _solicitar() {
    unawaited(ServicoArmazenamento.sincronizar());
  }

  void _ativar() {
    _timer?.cancel();
    _solicitar();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _solicitar());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _ativar();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _auth?.cancel();
    ServicoArmazenamento.aoSalvar = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
