import 'package:strider/l10n/texto_strider.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'cores_strider.dart';
import 'package:flutter/services.dart';

part 'treino_concluido.dart';

bool reduzirAnimacoes(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;

class ToqueStrider extends StatefulWidget {
  const ToqueStrider({
    super.key,
    required this.child,
    required this.onTap,
    this.radius = 20,
  });
  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  @override
  State<ToqueStrider> createState() => _ToqueStriderState();
}

class _ToqueStriderState extends State<ToqueStrider> {
  bool _pressed = false;
  void _press(bool value) {
    if (mounted) setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(covariant ToqueStrider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null) _pressed = false;
  }

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _pressed && !reduzirAnimacoes(context) ? .98 : 1,
    duration: reduzirAnimacoes(context)
        ? Duration.zero
        : const Duration(milliseconds: 110),
    curve: Curves.easeOut,
    child: AnimatedContainer(
      duration: reduzirAnimacoes(context)
          ? Duration.zero
          : const Duration(milliseconds: 100),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.radius),
        color: _pressed && widget.onTap != null
            ? const Color(0x18FFFFFF)
            : Colors.transparent,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onHighlightChanged: widget.onTap == null ? null : _press,
          overlayColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.pressed)
                ? const Color(0x33FFFFFF)
                : Colors.transparent,
          ),
          splashColor: const Color(0x33FFFFFF),
          borderRadius: BorderRadius.circular(widget.radius),
          onTapDown: widget.onTap == null ? null : (_) => _press(true),
          onTapCancel: () => _press(false),
          onTapUp: (_) => _press(false),
          onTap: widget.onTap == null
              ? null
              : () {
                  unawaited(HapticFeedback.selectionClick().catchError((_) {}));
                  widget.onTap!();
                },
          child: widget.child,
        ),
      ),
    ),
  );
}

class SurgirStrider extends StatelessWidget {
  const SurgirStrider({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: reduzirAnimacoes(context) ? 1 : 0, end: 1),
    duration: reduzirAnimacoes(context)
        ? Duration.zero
        : const Duration(milliseconds: 380),
    curve: Curves.easeOutCubic,
    child: child,
    builder: (_, value, child) => Opacity(
      opacity: value,
      child: Transform.scale(scale: .88 + .12 * value, child: child),
    ),
  );
}

/// Não inicia sensores nem cronômetro. Retorna true somente após os três segundos.
class ContagemCorrida extends StatefulWidget {
  const ContagemCorrida({super.key});
  @override
  State<ContagemCorrida> createState() => _ContagemCorridaState();
}

class _ContagemCorridaState extends State<ContagemCorrida>
    with WidgetsBindingObserver {
  int _numero = 3;
  Timer? _timer;
  bool _fechada = false;
  void _encerrar(bool iniciar) {
    if (_fechada) return;
    _fechada = true;
    _timer?.cancel();
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context, iniciar);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_numero == 1) {
        _encerrar(true);
      } else {
        setState(() => _numero--);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) {
      _encerrar(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    backgroundColor: Colors.transparent,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          radius: .78,
          colors: [Color(0xF2202020), Color(0xF4171717), Color(0xFF080808)],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const TextoStrider(
                  'PREPARE-SE',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 4,
                    color: Colors.white,
                    shadows: [Shadow(color: Color(0x66FFFFFF), blurRadius: 12)],
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  label: '$_numero',
                  excludeSemantics: true,
                  child: AnimatedSwitcher(
                    duration: reduzirAnimacoes(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 240),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: animation.drive(
                          Tween(
                            begin: .84,
                            end: 1.0,
                          ).chain(CurveTween(curve: Curves.easeOutBack)),
                        ),
                        child: child,
                      ),
                    ),
                    child: _NumeroContagem(
                      key: ValueKey(_numero),
                      text: '$_numero',
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                TextButton.icon(
                  onPressed: () => _encerrar(false),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: const Color(0x22FFFFFF),
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    shape: const StadiumBorder(
                      side: BorderSide(color: Color(0xFF464646)),
                    ),
                  ),
                  icon: const Icon(Icons.close, size: 19),
                  label: const TextoStrider('Cancelar'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _NumeroContagem extends StatelessWidget {
  const _NumeroContagem({super.key, required this.text});

  final String text;
  static const _style = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 164,
    height: 1,
    fontWeight: FontWeight.w800,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  // All layers use the same Text layout, including MediaQuery accessibility
  // settings and inherited line-height behavior.
  Widget _camada(TextStyle style) =>
      Text(text, style: style, textAlign: TextAlign.center);

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    clipBehavior: Clip.none,
    children: [
      _camada(
        _style.copyWith(
          color: const Color(0xFF464646),
          shadows: const [
            Shadow(color: Color(0xFF383838), offset: Offset(0, 6)),
            Shadow(
              color: Color(0x99FFFFFF),
              offset: Offset(0, 3),
              blurRadius: 22,
            ),
            Shadow(
              color: Color(0xCC090909),
              offset: Offset(0, 12),
              blurRadius: 18,
            ),
          ],
        ),
      ),
      ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF4F4F4), Color(0xFFFFFFFF), Color(0xFFEFEFEF)],
        ).createShader(bounds),
        child: _camada(_style.copyWith(color: Colors.white)),
      ),
      _camada(
        _style.copyWith(
          foreground: Paint()
            ..color = const Color(0xFFDDDDDD)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.25,
        ),
      ),
    ],
  );
}
