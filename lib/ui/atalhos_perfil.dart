import 'package:flutter/material.dart';

import '../servico_feed.dart';
import '../social/grupos_perfil.dart';
import '../telas/historico_duelos.dart';
import 'atalho_estante_trofeus.dart';
import 'atalho_perfil_quadrado.dart';
import 'strider_ui.dart';

class AtalhosPerfil extends StatefulWidget {
  const AtalhosPerfil({
    super.key,
    required this.user,
    this.nome,
    this.service,
    this.trofeusLocais,
    this.revisao = 0,
    this.visualPerfil = false,
  });

  final String? user, nome;
  final ServicoFeed? service;
  final List<Map<String, dynamic>>? trofeusLocais;
  final int revisao;
  final bool visualPerfil;

  @override
  State<AtalhosPerfil> createState() => _AtalhosPerfilState();
}

class _AtalhosPerfilState extends State<AtalhosPerfil> {
  late final _service = widget.service ?? ServicoFeed();

  @override
  Widget build(BuildContext context) {
    final usuario = widget.user;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: AtalhoEstanteTrofeus(
              user: usuario,
              nome: widget.nome,
              service: usuario == null ? null : _service,
              trofeusLocais: widget.trofeusLocais,
              revisao: widget.revisao,
              visualPerfil: widget.visualPerfil,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: usuario == null
                ? AtalhoPerfilQuadrado(
                    icone: Icons.shield_outlined,
                    titulo: 'Clã',
                    cor: StriderUI.primary,
                    subtitulo: 'Entre na conta',
                    visualPerfil: widget.visualPerfil,
                  )
                : GruposPerfil(
                    user: usuario,
                    service: _service,
                    compacto: true,
                    visualPerfil: widget.visualPerfil,
                  ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: usuario == null
                ? AtalhoPerfilQuadrado(
                    icone: Icons.bolt_outlined,
                    titulo: 'Histórico de Duelos',
                    cor: StriderUI.primary,
                    subtitulo: 'Entre na conta',
                    visualPerfil: widget.visualPerfil,
                  )
                : AcessoHistoricoDuelos(
                    user: usuario,
                    service: _service,
                    compacto: true,
                    visualPerfil: widget.visualPerfil,
                  ),
          ),
        ],
      ),
    );
  }
}
