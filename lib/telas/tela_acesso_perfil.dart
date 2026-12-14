import 'package:strider/l10n/texto_strider.dart';
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../servico_armazenamento.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../servico_perfil_fisico.dart';
import '../modelos/dados_fisicos.dart';
import 'tela_dados_fisicos.dart';
import 'tela_dashboard.dart';
import 'tela_boas_vindas.dart';

/// Authentication destinations pass through this gate before constructing
/// Dashboard, so deep-link consumers cannot open a duel before onboarding.
class TelaAcessoPerfil extends StatefulWidget {
  const TelaAcessoPerfil({super.key, this.service, this.destino});
  final ServicoPerfilFisico? service;
  final Widget? destino;
  @override
  State<TelaAcessoPerfil> createState() => _TelaAcessoPerfilState();
}

class _TelaAcessoPerfilState extends State<TelaAcessoPerfil> {
  late Future<DadosFisicos?> _perfil;
  bool _concluido = false;
  bool _contaMudou = false;
  StreamSubscription<AuthState>? _auth;
  @override
  void initState() {
    super.initState();
    if (widget.service == null) {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser?.id;
      _contaMudou = uid == null;
      _auth = client.auth.onAuthStateChange.listen((_) {
        if (mounted && client.auth.currentUser?.id != uid) {
          setState(() => _contaMudou = true);
        }
      }, onError: (Object _) {});
    }
    _carregar();
  }

  @override
  void dispose() {
    _auth?.cancel();
    super.dispose();
  }

  void _carregar() {
    _perfil = widget.service?.carregar() ?? _carregarPerfil();
  }

  Future<DadosFisicos?> _carregarPerfil() async {
    final conta = ServicoArmazenamento.contaAtual;
    try {
      final rede = await Connectivity().checkConnectivity();
      if (rede.every((tipo) => tipo == ConnectivityResult.none)) {
        final dados = await ServicoArmazenamento.carregarDados();
        if (conta != ServicoArmazenamento.contaAtual) {
          throw StateError('A conta mudou.');
        }
        final perfil = DadosFisicos.fromMap(dados['fisico']);
        if (perfil != null) return perfil;
      }
    } catch (_) {
      // O serviço habitual também tenta o cache se a rede falhar.
    }
    return ServicoPerfilFisico().carregar();
  }

  @override
  Widget build(BuildContext context) => _contaMudou
      ? const TelaBoasVindas()
      : _concluido
      ? widget.destino ?? const TelaDashboard()
      : FutureBuilder<DadosFisicos?>(
          future: _perfil,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (s.hasError) {
              return Scaffold(
                body: SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const TextoStrider(
                            'Conecte-se para preparar seu perfil de corrida.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () => setState(_carregar),
                            child: const TextoStrider('TENTAR NOVAMENTE'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }
            if (s.data != null) return widget.destino ?? const TelaDashboard();
            return TelaDadosFisicos(
              service: widget.service,
              onConcluido: () => setState(() => _concluido = true),
            );
          },
        );
}
