import 'package:strider/l10n/texto_strider.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'strider_ui.dart';

String textoTempoDuelo(Duration restante) {
  final s = (restante.inMilliseconds / 1000).ceil().clamp(0, 864000000);
  final h = (s ~/ 3600) % 24, m = (s ~/ 60) % 60, seg = s % 60, d = s ~/ 86400;
  String two(int n) => n.toString().padLeft(2, '0');
  return d > 0
      ? '${two(d)}d ${two(h)}h ${two(m)}m ${two(seg)}s'
      : '${two(h)}:${two(m)}:${two(seg)}';
}

class CronometroDuelo extends StatefulWidget {
  const CronometroDuelo({
    super.key,
    required this.endsAt,
    required this.status,
    this.serverNow,
    this.onExpired,
    this.now,
  });
  final String endsAt, status;
  final String? serverNow;
  final VoidCallback? onExpired;
  final DateTime Function()? now;
  @override
  State<CronometroDuelo> createState() => _CronometroDueloState();
}

class _CronometroDueloState extends State<CronometroDuelo> {
  Timer? timer;
  late DateTime baseline;
  late DateTime localBaseline;
  final elapsed = Stopwatch();
  bool notified = false;
  @override
  void initState() {
    super.initState();
    sync();
  }

  void sync() {
    baseline = DateTime.tryParse(widget.serverNow ?? '') ?? DateTime.now();
    localBaseline = widget.now?.call() ?? DateTime.now();
    elapsed
      ..reset()
      ..start();
    timer?.cancel();
    if (widget.status == 'active') {
      timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() {});
          checkEnd();
        }
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) checkEnd();
      });
    }
  }

  @override
  void didUpdateWidget(CronometroDuelo old) {
    super.didUpdateWidget(old);
    if (old.endsAt != widget.endsAt || old.status != widget.status) {
      notified = false;
    }
    if (old.endsAt != widget.endsAt ||
        old.status != widget.status ||
        old.serverNow != widget.serverNow) {
      sync();
    }
  }

  Duration get remaining =>
      (DateTime.tryParse(widget.endsAt) ?? baseline).difference(
        baseline.add(
          widget.now == null
              ? elapsed.elapsed
              : widget.now!().difference(localBaseline),
        ),
      );
  void checkEnd() {
    if (!notified &&
        widget.status == 'active' &&
        remaining.inMilliseconds <= 0) {
      notified = true;
      timer?.cancel();
      widget.onExpired?.call();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    elapsed.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.status == 'open') {
      return const TextoStrider(
        'Aguardando aceite para iniciar a contagem',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: Colors.white54),
      );
    }
    if (widget.status != 'active') return const SizedBox.shrink();
    final zero = remaining.inMilliseconds <= 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Text(
            textoTempoDuelo(remaining),
            style: TextStyle(
              fontFamily: StriderUI.font,
              fontFeatures: const [FontFeature.tabularFigures()],
              fontWeight: FontWeight.w700,
              fontSize: 28,
              color: zero ? StriderUI.emphasis : StriderUI.primary,
            ),
          ),
          Text(
            zero ? 'ENCERRADO / APURANDO RESULTADO' : 'TEMPO RESTANTE',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, letterSpacing: 1),
          ),
        ],
      ),
    );
  }
}
