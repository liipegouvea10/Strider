import 'dart:async';

import 'package:flutter/material.dart';
import '../ui/strider_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../ui/emblema_boas_vindas.dart';
import '../ui/feedback_strider.dart';
import 'tela_boas_vindas.dart';
import 'tela_acesso_perfil.dart';

class TelaSplash extends StatefulWidget {
  final Widget? destino;
  const TelaSplash({super.key, this.destino});
  @override
  State<TelaSplash> createState() => _TelaSplashState();
}

class _TelaSplashState extends State<TelaSplash> {
  late final Timer _abertura;

  @override
  void initState() {
    super.initState();
    _abertura = Timer(const Duration(milliseconds: 1550), _abrir);
  }

  @override
  void dispose() {
    _abertura.cancel();
    super.dispose();
  }

  void _abrir() {
    final destino = widget.destino;
    final conectado =
        destino == null && Supabase.instance.client.auth.currentSession != null;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, a, b) =>
            destino ??
            (conectado ? const TelaAcessoPerfil() : const TelaBoasVindas()),
        transitionsBuilder: (_, a, b, child) =>
            FadeTransition(opacity: a, child: child),
        transitionDuration: reduzirAnimacoes(context)
            ? Duration.zero
            : const Duration(milliseconds: 350),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const marca = RepaintBoundary(
      child: LogotipoStrider(size: 128, fontSize: 32, vertical: true),
    );
    return Scaffold(
      backgroundColor: StriderUI.bg,
      body: Center(
        child: reduzirAnimacoes(context)
            ? marca
            : TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 850),
                curve: Curves.easeOutCubic,
                child: marca,
                builder: (_, valor, child) => Opacity(
                  opacity: valor,
                  child: Transform.scale(
                    scale: .92 + .08 * valor,
                    child: child,
                  ),
                ),
              ),
      ),
    );
  }
}
