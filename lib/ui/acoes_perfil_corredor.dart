import 'package:flutter/material.dart';
import 'feedback_strider.dart';
import 'strider_ui.dart';

/// Visual variant local to public profiles; other follow controls keep their style.
class AcoesPerfilCorredor extends StatelessWidget {
  const AcoesPerfilCorredor({
    super.key,
    required this.following,
    required this.onSeguir,
    required this.onDesafiar,
  });
  final bool following;
  final VoidCallback? onSeguir;
  final VoidCallback onDesafiar;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 4),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 2,
                child: _AcaoPerfil(
                  key: const ValueKey('acao-seguir-perfil'),
                  label: following ? '✓ Seguindo' : '+ Seguir',
                  destaque: !following,
                  onTap: onSeguir,
                  semantics: following ? 'Deixar de seguir' : 'Seguir corredor',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: _AcaoPerfil(
                  key: const ValueKey('acao-desafiar-perfil'),
                  label: 'Desafiar para Duelo',
                  icon: Icons.bolt,
                  onTap: onDesafiar,
                  destaque: true,
                  bordaDestacada: true,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AcaoPerfil extends StatelessWidget {
  const _AcaoPerfil({
    super.key,
    required this.label,
    required this.onTap,
    this.destaque = false,
    this.bordaDestacada = false,
    this.icon,
    this.semantics,
  });
  final String label;
  final VoidCallback? onTap;
  final bool destaque, bordaDestacada;
  final IconData? icon;
  final String? semantics;
  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = destaque && enabled ? const Color(0xFF1F1F1F) : Colors.white;
    return Semantics(
      button: true,
      enabled: enabled,
      label: semantics,
      child: AnimatedContainer(
        clipBehavior: Clip.antiAlias,
        duration: const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: destaque && enabled
              ? StriderUI.primaryGradient
              : StriderUI.cardGradient,
          border: Border.all(
            color: destaque && enabled
                ? StriderUI.primary
                : bordaDestacada
                ? StriderUI.outline
                : StriderUI.divider,
          ),
        ),
        child: ToqueStrider(
          radius: 16,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: color, size: 18),
                    const SizedBox(width: 5),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        color: enabled ? color : Colors.white38,
                        fontSize: 13,
                        fontWeight: destaque
                            ? FontWeight.w800
                            : FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
