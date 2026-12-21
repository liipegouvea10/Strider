import 'package:strider/l10n/texto_strider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'cores_strider.dart';
import 'emblema_boas_vindas.dart';
import 'feedback_strider.dart';
import 'package:flutter/material.dart';
import '../servico_social.dart';
import 'moldura_premium.dart';
import 'estrelas_prestigio.dart';
import 'emblema_progressao.dart';
import 'icones_perfil.dart';

/// The top-level Home and Profile keep their approved card outlines.
class ContornosDestacados extends InheritedWidget {
  const ContornosDestacados({super.key, required super.child});
  static bool de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ContornosDestacados>() != null;
  @override
  bool updateShouldNotify(ContornosDestacados oldWidget) => false;
}

/// Removes decorative outlines without changing tap, focus or selection states.
class SuperficiesSemContorno extends InheritedWidget {
  const SuperficiesSemContorno({super.key, required super.child});

  static bool de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SuperficiesSemContorno>() !=
      null;

  @override
  bool updateShouldNotify(SuperficiesSemContorno oldWidget) => false;
}

class StriderUI {
  static Color contorno(BuildContext context, Color original) =>
      SuperficiesSemContorno.de(context)
      ? Colors.transparent
      : ContornosDestacados.de(context)
      ? original
      : original.withValues(alpha: .38);
  static double espessuraContorno(BuildContext context) =>
      ContornosDestacados.de(context) ? 1 : .65;

  static Color corMoldura(String? id) => switch (id) {
    'Cyber' => const Color(0xFF42D9EA),
    'Ouro' => const Color(0xFFFFC86B),
    'Fogo' => const Color(0xFFFF7043),
    _ => primary,
  };
  static const bg = Color(0xFF080808),
      surface = Color(0xFF181818),
      surfaceRaised = Color(0xFF202020),
      divider = Color(0xFF2D2D2D),
      outline = Color(0xFF393939),
      dividerSuave = Color(0xFF202020),
      outlineSuave = Color(0xFF292929),
      selectedSurface = Color(0xFF102C1E),
      activeText = verdeStrider,
      primary = Colors.white,
      secondary = Color(0xFFD6D6D6),
      emphasis = Color(0xFFECECEC);
  static const font = 'PlusJakartaSans';
  static const cardGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [surface, Color(0xFF121212), Color(0xFF101010)],
  );
  static Color? corPodio(int posicao) => switch (posicao) {
    1 => const Color(0xFFFFD77D),
    2 => const Color(0xFFD5DDE9),
    3 => const Color(0xFFE4A683),
    _ => null,
  };
  static const fundoPrimeiroLugar = [Color(0xFF272118), Color(0xFF141311)];
  static const primaryGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFFFFF), Color(0xFFEFEFEF), Color(0xFFDCDCDC)],
  );
  static const number = TextStyle(
    fontFamily: StriderUI.font,
    fontWeight: FontWeight.w700,
    fontSize: 38,
    letterSpacing: -.4,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const metricaCorrida = TextStyle(
    fontFamily: font,
    fontStyle: FontStyle.normal,
    fontWeight: FontWeight.w700,
    fontSize: 24,
    letterSpacing: 0,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static Widget _buttonLayer(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
    bool filled,
  ) {
    final disabled = states.contains(WidgetState.disabled);
    final pressed = states.contains(WidgetState.pressed);
    // Keep explicit run and warning colors over the default white gradient.
    Color? accent;
    if (filled) {
      bool inspect(Widget widget) {
        if (widget is ButtonStyleButton) {
          final color = widget.style?.backgroundColor?.resolve(states);
          if (color == verdeStrider) {
            accent = verdeStrider;
          } else if (color != null &&
              color.a > .9 &&
              color.computeLuminance() > .08 &&
              color.r > color.g * 1.1) {
            accent = color;
          }
          return false;
        }
        return true;
      }

      if (inspect(context.widget)) {
        context.visitAncestorElements((element) => inspect(element.widget));
      }
    }
    final background = AnimatedContainer(
      clipBehavior: Clip.antiAlias,
      duration: const Duration(milliseconds: 100),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: filled && !disabled && accent == null
            ? pressed
                  ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFFCDCDCD),
                        Color(0xFFBDBDBD),
                        Color(0xFFAAAAAA),
                      ],
                    )
                  : primaryGradient
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: disabled
                    ? const [surfaceRaised, surface]
                    : accent != null
                    ? [
                        Color.lerp(accent, Colors.white, .12)!,
                        accent!,
                        Color.lerp(accent, Colors.black, .18)!,
                      ]
                    : pressed
                    ? const [selectedSurface, surface]
                    : StriderUI.cardGradient.colors,
              ),
        border: Border.all(
          color: disabled
              ? divider
              : accent != null
              ? Color.lerp(accent, Colors.white, .25)!
              : filled
              ? primary
              : pressed
              ? activeText
              : contorno(context, outline),
          width: filled ? 1 : espessuraContorno(context),
        ),
      ),
      child: child,
    );
    final animate = !reduzirAnimacoes(context);
    return AnimatedScale(
      scale: pressed && !disabled && animate ? .97 : 1,
      duration: animate ? const Duration(milliseconds: 85) : Duration.zero,
      curve: Curves.easeOutCubic,
      child: background,
    );
  }

  static Color? _selectedColor(Set<WidgetState> states) =>
      states.contains(WidgetState.selected) &&
          !states.contains(WidgetState.disabled)
      ? verdeStrider
      : null;

  static ThemeData get theme {
    GoogleFonts.config.allowRuntimeFetching = false;
    final base = ThemeData.dark().textTheme.apply(
      bodyColor: Colors.white,
      displayColor: Colors.white,
    );
    final body = GoogleFonts.plusJakartaSansTextTheme(base).copyWith(
      bodyLarge: GoogleFonts.plusJakartaSans(
        textStyle: base.bodyLarge,
        fontWeight: FontWeight.w500,
      ),
      bodyMedium: GoogleFonts.plusJakartaSans(
        textStyle: base.bodyMedium,
        fontWeight: FontWeight.w500,
      ),
      bodySmall: GoogleFonts.plusJakartaSans(
        textStyle: base.bodySmall,
        fontWeight: FontWeight.w500,
      ),
      labelLarge: GoogleFonts.plusJakartaSans(
        textStyle: base.labelLarge,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: GoogleFonts.plusJakartaSans(
        textStyle: base.labelMedium,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: GoogleFonts.plusJakartaSans(
        textStyle: base.labelSmall,
        fontWeight: FontWeight.w600,
      ),
      titleMedium: GoogleFonts.plusJakartaSans(
        textStyle: base.titleMedium,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: GoogleFonts.plusJakartaSans(
        textStyle: base.titleSmall,
        fontWeight: FontWeight.w600,
      ),
    );
    TextStyle heading(
      TextStyle? style, {
      FontWeight weight = FontWeight.w700,
    }) => GoogleFonts.plusJakartaSans(
      textStyle: style,
      fontWeight: weight,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final titles = body.copyWith(
      displayLarge: heading(base.displayLarge, weight: FontWeight.w800),
      displayMedium: heading(base.displayMedium, weight: FontWeight.w800),
      displaySmall: heading(base.displaySmall, weight: FontWeight.w800),
      headlineLarge: heading(base.headlineLarge),
      headlineMedium: heading(base.headlineMedium),
      headlineSmall: heading(base.headlineSmall),
      titleLarge: heading(base.titleLarge),
    );
    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      splashFactory: InkRipple.splashFactory,
      splashColor: primary.withValues(alpha: .18),
      highlightColor: primary.withValues(alpha: .08),
      fontFamily: font,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        primary: primary,
        onPrimary: Colors.black,
        onSecondary: Colors.black,
        secondaryContainer: selectedSurface,
        onSecondaryContainer: activeText,
        tertiary: emphasis,
        onTertiary: Colors.black,
        tertiaryContainer: selectedSurface,
        onTertiaryContainer: activeText,
        surfaceTint: Colors.transparent,
        inversePrimary: Colors.black,
        secondary: primary,
        primaryContainer: selectedSurface,
        onPrimaryContainer: activeText,
        surface: surface,
        surfaceContainerLow: surface,
        surfaceContainer: surface,
        surfaceContainerHigh: surfaceRaised,
        surfaceContainerHighest: surfaceRaised,
        onSurface: Colors.white,
        onSurfaceVariant: secondary,
        outline: outline,
        outlineVariant: divider,
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: primary,
        textColor: Colors.black,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      textTheme: titles,
      dividerTheme: const DividerThemeData(color: dividerSuave, thickness: .65),
      dialogTheme: const DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        modalBackgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      listTileTheme: ListTileThemeData(
        titleTextStyle: body.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        subtitleTextStyle: body.bodySmall,
        iconColor: primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      cardTheme: const CardThemeData(
        elevation: 0,
        color: surface,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: verdeStrider,
        linearTrackColor: surfaceRaised,
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
          (states) => _selectedColor(states) ?? surfaceRaised,
        ),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return Colors.white38;
          return states.contains(WidgetState.selected) ? bg : secondary;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => _selectedColor(states) ?? outline,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(_selectedColor),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(_selectedColor),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: selectedSurface,
        checkmarkColor: activeText,
        labelStyle: WidgetStateTextStyle.resolveWith(
          (states) => body.labelMedium!.copyWith(
            color: _selectedColor(states) ?? primary,
          ),
        ),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: (_selectedColor(states) ?? divider).withValues(alpha: .4),
            width: .65,
          ),
        ),
        elevation: 0,
        pressElevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style:
            OutlinedButton.styleFrom(
              backgroundColor: surface,
              foregroundColor: Colors.white,
              elevation: 0,
              shadowColor: Colors.transparent,
              minimumSize: const Size(0, 48),
              side: const BorderSide(color: Colors.white24),
              textStyle: const TextStyle(
                fontFamily: font,
                fontWeight: FontWeight.w600,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ).copyWith(
              backgroundBuilder: (context, states, child) =>
                  _buttonLayer(context, states, child, false),
              overlayColor: _pressOverlay,
              foregroundColor: _buttonForeground,
              side: const WidgetStatePropertyAll(BorderSide.none),
            ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style:
            FilledButton.styleFrom(
              elevation: 0,
              shadowColor: Colors.transparent,
              backgroundColor: primary,
              foregroundColor: Colors.black,
              minimumSize: const Size(0, 54),
              textStyle: const TextStyle(
                fontFamily: font,
                fontWeight: FontWeight.w800,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ).copyWith(
              backgroundBuilder: (context, states, child) =>
                  _buttonLayer(context, states, child, true),
              overlayColor: _pressOverlay,
              foregroundColor: _primaryForeground,
            ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(overlayColor: _pressOverlay),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
          elevation: const WidgetStatePropertyAll(0),
          shadowColor: const WidgetStatePropertyAll(Colors.transparent),
          backgroundColor: const WidgetStatePropertyAll(primary),
          foregroundColor: _primaryForeground,
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontFamily: font, fontWeight: FontWeight.w800),
          ),
          overlayColor: _pressOverlay,
          backgroundBuilder: (context, states, child) =>
              _buttonLayer(context, states, child, true),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(overlayColor: _pressOverlay),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: outlineSuave, width: .65),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: verdeStrider.withValues(alpha: .55),
            width: .85,
          ),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  static final _pressOverlay = WidgetStateProperty.resolveWith<Color?>(
    (states) => states.contains(WidgetState.pressed)
        ? const Color(0x33FFFFFF)
        : Colors.transparent,
  );
  static final _buttonForeground = WidgetStateProperty.resolveWith<Color?>(
    (states) => states.contains(WidgetState.disabled)
        ? Colors.white38
        : states.contains(WidgetState.pressed)
        ? const Color(0xFFEEEEEE)
        : Colors.white,
  );
  static final _primaryForeground = WidgetStateProperty.resolveWith<Color?>(
    (states) =>
        states.contains(WidgetState.disabled) ? Colors.white38 : Colors.black,
  );
}

class EmblemaStrider extends StatelessWidget {
  final double size;
  const EmblemaStrider({super.key, this.size = 64});
  @override
  Widget build(BuildContext context) => EmblemaBoasVindas(size: size);
}

class PremiumCard extends StatelessWidget {
  final Widget child;
  final Color accent;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final List<Color>? gradientColors;
  final bool corredor;
  const PremiumCard({
    super.key,
    required this.child,
    this.accent = StriderUI.primary,
    this.borderColor,
    this.padding = const EdgeInsets.all(20),
    this.gradientColors,
    this.corredor = false,
  });
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      color: StriderUI.surface,
      gradient: gradientColors == null
          ? StriderUI.cardGradient
          : LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: gradientColors!,
            ),
      border: Border.all(
        color:
            borderColor ??
            StriderUI.contorno(
              context,
              accent == StriderUI.primary
                  ? StriderUI.divider
                  : Color.lerp(StriderUI.divider, accent, .12)!,
            ),
        width: StriderUI.espessuraContorno(context),
      ),
    ),
    child: Material(
      type: MaterialType.transparency,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding,
        child: corredor ? MarcaDaguaCorredor(child: child) : child,
      ),
    ),
  );
}

/// Ornamento discreto: não participa da leitura nem intercepta os controles.
class MarcaDaguaCorredor extends StatelessWidget {
  const MarcaDaguaCorredor({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      const Positioned.fill(
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: Align(
              alignment: Alignment.centerRight,
              child: Icon(
                Icons.directions_run,
                size: 168,
                color: Color(0x10FFFFFF),
              ),
            ),
          ),
        ),
      ),
      child,
    ],
  );
}

class StriderAvatar extends StatelessWidget {
  final String avatar;
  final double radius;
  final bool story;
  final Color frame;
  final String? frameId;
  final EstiloMoldura? estiloMoldura;
  final bool animarMoldura;
  final int prestigio;
  final bool seloPrestigio3D;
  final bool aroPerfil;
  const StriderAvatar({
    super.key,
    required this.avatar,
    this.radius = 25,
    this.story = false,
    this.frame = StriderUI.primary,
    this.frameId,
    this.estiloMoldura,
    this.animarMoldura = true,
    this.prestigio = 0,
    this.seloPrestigio3D = false,
    this.aroPerfil = false,
  });
  @override
  Widget build(BuildContext context) {
    final mostrarAro =
        aroPerfil &&
        !story &&
        (estiloMoldura ?? EstiloMoldura.obter(frameId)).id == 'Padrao';
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        color: StriderUI.bg,
        gradient: mostrarAro
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [StriderUI.surfaceRaised, StriderUI.bg],
              )
            : null,
      ),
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
      estiloPersonalizado: estiloMoldura,
      animada: animarMoldura,
      story: story,
      corPadrao: frame,
      child: SizedBox.square(
        dimension: radius * 2,
        child: mostrarAro
            ? Center(
                child: FractionallySizedBox(
                  widthFactor: avatar.startsWith('photo:') ? 1 : .56,
                  heightFactor: avatar.startsWith('photo:') ? 1 : .56,
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: StriderUI.outline, width: 1.25),
                    ),
                    child: ClipOval(child: content),
                  ),
                ),
              )
            : content,
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        portrait,
        if (prestigio > 0 && seloPrestigio3D)
          Positioned(
            right: radius * .07,
            bottom: radius * .12,
            child: IgnorePointer(
              child: SeloPrestigio3D(
                nivel: prestigio,
                tamanho: (radius * .50).clamp(12.0, 36.0),
              ),
            ),
          )
        else if (prestigio > 0)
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
  final TextStyle? estiloValor;
  final IconData? icone;
  const Metrica(
    this.value,
    this.label, {
    super.key,
    this.color = Colors.white,
    this.estiloValor,
    this.icone,
  });
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (icone case final simbolo?) ...[
        Icon(simbolo, size: 20, color: StriderUI.activeText),
        const SizedBox(height: 6),
      ],
      FittedBox(
        child: Text(
          value,
          style: (estiloValor ?? StriderUI.number.copyWith(fontSize: 28))
              .copyWith(color: color),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        mensagemStrider(context, label).toUpperCase(),
        style: const TextStyle(
          color: StriderUI.secondary,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      ),
    ],
  );
}

/// Superfície pressionável compartilhada por abas e ações de perfil.
class BotaoRelevo extends StatelessWidget {
  const BotaoRelevo({
    super.key,
    required this.child,
    required this.onTap,
    this.ativo = false,
    this.compacto = false,
    this.visualPerfil = false,
    this.contorno = false,
  });
  final Widget child;
  final VoidCallback? onTap;
  final bool ativo;
  final bool compacto;
  final bool visualPerfil;
  final bool contorno;

  static Duration duracaoSelecao(BuildContext context) =>
      reduzirAnimacoes(context)
      ? Duration.zero
      : const Duration(milliseconds: 160);
  @override
  Widget build(BuildContext context) => AnimatedContainer(
    clipBehavior: Clip.antiAlias,
    duration: duracaoSelecao(context),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      color: ativo
          ? StriderUI.selectedSurface
          : visualPerfil
          ? StriderUI.bg
          : StriderUI.surface,
      border: Border.all(
        color: StriderUI.contorno(
          context,
          ativo
              ? StriderUI.activeText
              : contorno
              ? StriderUI.outline
              : visualPerfil
              ? Colors.transparent
              : StriderUI.divider,
        ),
        width: StriderUI.espessuraContorno(context),
      ),
    ),
    child: ToqueStrider(
      radius: 16,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compacto ? 10 : 8,
          vertical: compacto ? 5 : 12,
        ),
        child: IconTheme(
          data: IconThemeData(
            color: ativo ? StriderUI.activeText : Colors.white,
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color: ativo ? StriderUI.activeText : Colors.white,
            ),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class BadgeRelevo extends StatelessWidget {
  const BadgeRelevo({
    super.key,
    required this.child,
    this.color = StriderUI.primary,
    this.padding = const EdgeInsets.all(10),
  });
  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: .25), color.withValues(alpha: .06)],
      ),
      border: Border.all(color: color.withValues(alpha: .3)),
    ),
    child: child,
  );
}

class ProgressoRelevo extends StatelessWidget {
  const ProgressoRelevo({
    super.key,
    required this.value,
    this.height = 8,
    this.label,
  });
  final double value, height;
  final String? label;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    value: '${(value.clamp(0, 1) * 100).round()}%',
    child: Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: StriderUI.surfaceRaised,
        borderRadius: BorderRadius.circular(height),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value.clamp(0, 1),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height),
              gradient: gradienteVerde,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    ),
  );
}

class AbasPerfil3D extends StatefulWidget {
  const AbasPerfil3D({
    super.key,
    required this.selecionada,
    required this.onSelecionar,
    this.visualPerfil = false,
    this.onAbrirAtividades,
    this.onAbrirTrofeus,
  });
  final String selecionada;
  final ValueChanged<String> onSelecionar;
  final bool visualPerfil;
  final Future<void> Function()? onAbrirAtividades, onAbrirTrofeus;

  @override
  State<AbasPerfil3D> createState() => _AbasPerfil3DState();
}

class _AbasPerfil3DState extends State<AbasPerfil3D> {
  String? _abrindo;

  Future<void> _selecionar(String aba) async {
    if (_abrindo != null) return;
    final abrir = switch (aba) {
      'Atividades' => widget.onAbrirAtividades,
      'Troféus' => widget.onAbrirTrofeus,
      _ => null,
    };
    if (abrir == null) {
      widget.onSelecionar(aba);
      return;
    }
    setState(() => _abrindo = aba);
    try {
      final duracao = BotaoRelevo.duracaoSelecao(context);
      if (duracao > Duration.zero) await Future<void>.delayed(duracao);
      if (!mounted || ModalRoute.isCurrentOf(context) == false) return;
      await abrir();
    } finally {
      if (mounted) setState(() => _abrindo = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selecionada = _abrindo ?? widget.selecionada;
    final visualPerfil = widget.visualPerfil;
    return Row(
      children: [
        for (final (index, tab) in [
          ('Progresso', Icons.assignment_outlined),
          ('Atividades', Icons.show_chart),
          ('Troféus', Icons.emoji_events_outlined),
        ].indexed) ...[
          if (visualPerfil && index > 0) const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: visualPerfil
                  ? EdgeInsets.zero
                  : const EdgeInsets.symmetric(horizontal: 3),
              child: Semantics(
                selected: selecionada == tab.$1,
                child: BotaoRelevo(
                  visualPerfil: visualPerfil,
                  ativo: selecionada == tab.$1,
                  onTap: _abrindo != null ? null : () => _selecionar(tab.$1),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (visualPerfil)
                        IconePerfil3D(tab.$2, ativo: selecionada == tab.$1)
                      else
                        Icon(tab.$2, size: 22),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: TextoStrider(
                          tab.$1,
                          maxLines: 1,
                          style: const TextStyle(
                            fontFamily: StriderUI.font,
                            fontFeatures: [FontFeature.tabularFigures()],
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
