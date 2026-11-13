import 'package:flutter/material.dart';
import 'tela_login.dart';

/// Cadastro e login usam o mesmo fluxo OTP verificado pelo Supabase.
class TelaCadastro extends StatelessWidget {
  const TelaCadastro({super.key});

  @override
  Widget build(BuildContext context) => const TelaLogin();
}
