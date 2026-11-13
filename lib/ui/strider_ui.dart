import 'package:flutter/material.dart';
import '../servico_social.dart';
import 'moldura_premium.dart';
import 'estrelas_prestigio.dart';

class StriderUI {
  static Color corMoldura(String? id) => switch (id) {
    'Cyber' => cyan,
    'Ouro' => amber,
    'Fogo' => const Color(0xFFFF7043),
    _ => green,
  };
  static const bg = Color(0xFF121215),
      surface = Color(0xFF18181C),
      green = Color(0xFF19A94D),
      cyan = Color(0xFF42D9EA),
      amber = Color(0xFFFFC86B);
  static const number = TextStyle(
    fontWeight: FontWeight.w900,
    fontSize: 38,
    letterSpacing: -1.5,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static ThemeData get theme => ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: 'Montserrat',
    scaffoldBackgroundColor: bg,
    colorScheme: const ColorScheme.dark(
      primary: green,
      secondary: cyan,
      surface: surface,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: bg,
      elevation: 0,
      centerTitle: false,
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontSize: 36,
        fontWeight: FontWeight.w900,
        letterSpacing: -1.3,
      ),
      headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
      titleLarge: TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
      bodyMedium: TextStyle(fontSize: 14, height: 1.5),
      labelSmall: TextStyle(
        fontSize: 10,
        letterSpacing: 1.8,
        fontWeight: FontWeight.w700,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: green,
        foregroundColor: Colors.black,
        minimumSize: const Size(0, 54),
        textStyle: const TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.w900,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.white12),
      ),
    ),
  );
}

class EmblemaStrider extends StatelessWidget {
  final double size;
  const EmblemaStrider({super.key, this.size = 64});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: StriderUI.green,
      borderRadius: BorderRadius.circular(size * .26),
      boxShadow: [
        BoxShadow(
          color: StriderUI.green.withValues(alpha: .25),
          blurRadius: 32,
          offset: const Offset(0, 12),
        ),
        const BoxShadow(
          color: Colors.black54,
          blurRadius: 16,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: Text(
      'S',
      style: TextStyle(
        color: Colors.black,
        fontSize: size * .7,
        fontStyle: FontStyle.italic,
        fontWeight: FontWeight.w900,
        letterSpacing: -4,
      ),
    ),
  );
}

class PremiumCard extends StatelessWidget {
  final Widget child;
  final Color accent;
  final EdgeInsetsGeometry padding;
  final List<Color>? gradientColors;
  const PremiumCard({
    super.key,
    required this.child,
    this.accent = StriderUI.green,
    this.padding = const EdgeInsets.all(20),
    this.gradientColors,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors:
            gradientColors ??
            const [Color(0xFF22252A), StriderUI.surface, Color(0xFF141418)],
      ),
      border: Border.all(color: accent.withValues(alpha: .23)),
      boxShadow: [
        const BoxShadow(
          color: Color(0x99000000),
          blurRadius: 24,
          offset: Offset(0, 12),
        ),
        BoxShadow(
          color: accent.withValues(alpha: .045),
          blurRadius: 20,
          spreadRadius: 1,
          offset: const Offset(-2, -3),
        ),
      ],
    ),
    child: child,
  );
}

class StriderAvatar extends StatelessWidget {
  final String avatar;
  final double radius;
  final bool story;
  final Color frame;
  final String? frameId;
  final int prestigio;
  const StriderAvatar({
    super.key,
    required this.avatar,
    this.radius = 25,
    this.story = false,
    this.frame = StriderUI.green,
    this.frameId,
    this.prestigio = 0,
  });
  @override
  Widget build(BuildContext context) {
    Widget fallback = ColoredBox(
      color: StriderUI.bg,
      child: Center(
        child: Text(
          avatar.startsWith('photo:') ? '🏃' : avatar,
          style: TextStyle(fontSize: radius * .85),
        ),
      ),
    );
    Widget content = fallback;
    if (avatar.startsWith('photo:')) {
      content = FutureBuilder<String>(
        future: ServicoSocial.instance.url(avatar.substring(6)),
        builder: (context, s) => s.hasData
            ? Image.network(
                s.data!,
                fit: BoxFit.cover,
                errorBuilder: (_, e, st) => fallback,
              )
            : fallback,
      );
    }
    final portrait = MolduraPremium(
      radius: radius,
      id: frameId,
      story: story,
      corPadrao: frame,
      child: SizedBox(width: radius * 2, height: radius * 2, child: content),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        portrait,
        if (prestigio > 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: -5,
            child: IgnorePointer(
              child: Center(
                child: EstrelasPrestigio(
                  prestigio: prestigio,
                  tamanho: radius >= 38 ? 14 : 8,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class Metrica extends StatelessWidget {
  final String value, label;
  final Color color;
  const Metrica(this.value, this.label, {super.key, this.color = Colors.white});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FittedBox(
        child: Text(
          value,
          style: StriderUI.number.copyWith(fontSize: 28, color: color),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        label.toUpperCase(),
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      ),
    ],
  );
}
