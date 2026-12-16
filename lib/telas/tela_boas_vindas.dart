import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../ui/strider_ui.dart';
import '../ui/emblema_boas_vindas.dart';
import '../ui/cores_strider.dart';
import 'tela_login.dart';
import 'tela_dashboard.dart';

class TelaBoasVindas extends StatefulWidget {
  const TelaBoasVindas({super.key});

  @override
  State<TelaBoasVindas> createState() => _TelaBoasVindasState();
}

class _TelaBoasVindasState extends State<TelaBoasVindas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  late final Animation<double> _scale = Tween(
    begin: 1.0,
    end: 1.018,
  ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
      _pulse.value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Widget _entrada(Widget child, {int delay = 0}) =>
      MediaQuery.disableAnimationsOf(context)
      ? child
      : child.animate().fadeIn(
          delay: Duration(milliseconds: delay),
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeOut,
        );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (box.maxHeight - 56).clamp(0, double.infinity),
            ),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),
                  _entrada(const Center(child: EmblemaBoasVindas())),
                  const SizedBox(height: 20),
                  _entrada(
                    const Center(
                      child: Text(
                        'STRIDER',
                        style: TextStyle(
                          fontFamily: StriderUI.font,
                          fontFeatures: [FontFeature.tabularFigures()],
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 3.5,
                          fontSize: 32,
                        ),
                      ),
                    ),
                    delay: 100,
                  ),
                  const Spacer(),
                  const SizedBox(height: 36),
                  _entrada(
                    const TextoStrider(
                      'CADA PASSO.\nUM NOVO\nLIMITE.',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 46,
                        height: 1.05,
                        letterSpacing: -2,
                      ),
                    ),
                    delay: 180,
                  ),
                  const SizedBox(height: 22),
                  _entrada(
                    const TextoStrider(
                      'Seu ritmo. Sua equipe. Sua próxima conquista.',
                      style: TextStyle(color: Color(0xFFBDBDBD), height: 1.7),
                    ),
                    delay: 260,
                  ),
                  const SizedBox(height: 32),
                  const Spacer(),
                  ScaleTransition(
                    key: const ValueKey('pulso-comecar'),
                    scale: _scale,
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          elevation: 4,
                          backgroundColor: verdeStrider,
                          foregroundColor: Colors.black,
                          shadowColor: verdeStrider.withValues(alpha: .25),
                          textStyle: const TextStyle(
                            fontFamily: StriderUI.font,
                            fontFeatures: [FontFeature.tabularFigures()],
                            fontWeight: FontWeight.w700,
                            letterSpacing: .5,
                          ),
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const TelaLogin()),
                        ),
                        child: const TextoStrider('COMEÇAR AGORA  →'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const TelaLogin()),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: verdeStrider,
                        minimumSize: const Size(0, 52),
                        textStyle: const TextStyle(
                          fontFamily: StriderUI.font,
                          fontFeatures: [FontFeature.tabularFigures()],
                          fontWeight: FontWeight.w700,
                          letterSpacing: .5,
                        ),
                      ),
                      child: const TextoStrider('JÁ TENHO CONTA'),
                    ),
                  ),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const TelaDashboard(),
                        ),
                      ),
                      child: const TextoStrider(
                        'Explorar como visitante',
                        style: TextStyle(color: Colors.white38, fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
