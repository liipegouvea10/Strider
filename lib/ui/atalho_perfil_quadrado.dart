import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import 'strider_ui.dart';
import 'icones_perfil.dart';

class AtalhoPerfilQuadrado extends StatelessWidget {
  const AtalhoPerfilQuadrado({
    super.key,
    required this.icone,
    required this.titulo,
    required this.cor,
    this.subtitulo,
    this.onTap,
    this.visualPerfil = false,
    this.ativo = false,
  });

  final IconData icone;
  final String titulo;
  final Color cor;
  final String? subtitulo;
  final VoidCallback? onTap;
  final bool visualPerfil, ativo;

  @override
  Widget build(BuildContext context) {
    final escala = MediaQuery.textScalerOf(context);
    return Semantics(
      selected: ativo ? true : null,
      child: BotaoRelevo(
        ativo: ativo,
        visualPerfil: visualPerfil,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            if (visualPerfil)
              IconePerfil3D(icone, ativo: ativo)
            else
              Icon(icone, color: cor, size: 22),
            const SizedBox(height: 5),
            SizedBox(
              height: escala.scale(14) * 2.15,
              child: Center(
                child: TextoStrider(
                  titulo,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: StriderUI.font,
                    fontSize: 14,
                    height: 1.05,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (subtitulo case final texto?) ...[
              const SizedBox(height: 2),
              TextoStrider(
                texto,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  height: 1.16,
                  color: StriderUI.secondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
