import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../ui/strider_ui.dart';
import 'tela_boas_vindas.dart';
import 'tela_acesso_perfil.dart';

class TelaSplash extends StatefulWidget {
  final Widget? destino;
  const TelaSplash({super.key, this.destino});
  @override
  State<TelaSplash> createState() => _TelaSplashState();
}

class _TelaSplashState extends State<TelaSplash> {
  @override
  void initState() {
    super.initState();
    _abrir();
  }

  Future<void> _abrir() async {
    await Future<void>.delayed(const Duration(milliseconds: 1550));
    if (!mounted) return;
    final destino = widget.destino;
    final conectado =
        destino == null && Supabase.instance.client.auth.currentSession != null;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, a, b) =>
            destino ??
            (conectado ? const TelaAcessoPerfil() : const TelaBoasVindas()),
        transitionsBuilder: (_, a, b, child) =>
            FadeTransition(opacity: a, child: child),
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const EmblemaStrider(size: 104)
              .animate()
              .fadeIn(duration: 700.ms)
              .scale(
                begin: const Offset(.82, .82),
                end: const Offset(1, 1),
                curve: Curves.easeOutCubic,
                duration: 900.ms,
              ),
          const SizedBox(height: 32),
          const Text(
            'STRIDER',
            style: TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w900,
              letterSpacing: 6,
            ),
          ).animate(delay: 200.ms).fadeIn(duration: 650.ms),
          const SizedBox(height: 12),
          const Text(
            'ENCONTRE SEU PRÓXIMO LIMITE',
            style: TextStyle(
              color: Colors.white38,
              fontSize: 9,
              letterSpacing: 2.1,
            ),
          ).animate(delay: 450.ms).fadeIn(),
        ],
      ),
    ),
  );
}
