import 'package:flutter/material.dart';
import 'strider_ui.dart';

class PreviaComentario extends StatelessWidget {
  const PreviaComentario({
    super.key,
    required this.comentario,
    required this.onTap,
    this.onPerfil,
    this.semMoldura = false,
  });
  final Map<String, dynamic> comentario;
  final VoidCallback onTap;
  final ValueChanged<String>? onPerfil;
  final bool semMoldura;
  Widget _avatar() {
    final avatar = StriderAvatar(
      avatar: comentario['avatar'] ?? '🏃',
      frameId: comentario['frame'],
      prestigio: comentario['prestige'] ?? 0,
      radius: 14,
    );
    final autor = comentario['user_id'];
    final abrir = onPerfil;
    if (abrir == null || autor is! String || autor.isEmpty) return avatar;
    return Tooltip(
      message: "Ver perfil de ${comentario['name']}",
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => abrir(autor),
        child: avatar,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: semMoldura ? 0 : 10,
          vertical: 9,
        ),
        decoration: semMoldura
            ? null
            : BoxDecoration(
                color: const Color(0xE61B1B1B),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: StriderUI.divider),
              ),
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 320),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(0, .25),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
              child: child,
            ),
          ),
          child: Row(
            key: ValueKey(comentario['id']),
            children: [
              _avatar(),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${comentario['name']}  ',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      TextSpan(text: comentario['body'] as String? ?? ''),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chat_bubble_outline,
                size: 14,
                color: StriderUI.primary,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
