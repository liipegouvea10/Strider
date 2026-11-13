import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'tela_acesso_perfil.dart';

class TelaLogin extends StatefulWidget {
  final SupabaseClient? cliente;
  const TelaLogin({super.key, this.cliente});

  @override
  State<TelaLogin> createState() => _TelaLoginState();
}

class _TelaLoginState extends State<TelaLogin> {
  static const _tamanhoCodigo = 8;
  SupabaseClient get _cliente => widget.cliente ?? Supabase.instance.client;

  final _emailController = TextEditingController();
  final _codigoController = TextEditingController();

  bool _codigoEnviado = false;
  bool _carregando = false;

  @override
  void dispose() {
    _emailController.dispose();
    _codigoController.dispose();
    super.dispose();
  }

  // Função para enviar o código OTP real via Supabase para o e-mail
  Future<void> _enviarCodigo() async {
    if (_carregando) return;
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor, digite um e-mail válido!')),
      );
      return;
    }

    setState(() => _carregando = true);

    try {
      // Disparo real do código de 8 dígitos pelo Supabase Auth
      await _cliente.auth.signInWithOtp(email: email);

      if (!mounted) return;
      setState(() {
        _carregando = false;
        _codigoEnviado = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Código de acesso enviado para $email! Verifique sua caixa de entrada.',
          ),
          backgroundColor: const Color(0xFF19A94D),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _carregando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao enviar código: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  // Função para validar o código de 8 dígitos inserido pelo usuário no Supabase
  Future<void> _validarCodigoECriarAcesso() async {
    if (_carregando) return;
    final email = _emailController.text.trim();
    final codigoDigitado = _codigoController.text.trim();

    if (!RegExp(r'^\d{8}$').hasMatch(codigoDigitado)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('O código precisa ter exatamente 8 dígitos.'),
        ),
      );
      return;
    }

    setState(() => _carregando = true);

    try {
      // Verificação do token OTP no servidor do Supabase
      final response = await _cliente.auth.verifyOTP(
        email: email,
        token: codigoDigitado,
        type: OtpType.email,
      );

      if (!mounted) return;
      setState(() => _carregando = false);

      if (response.session != null) {
        // Autenticado com sucesso! Redireciona para a Dashboard
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const TelaAcessoPerfil()),
          (route) => false,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Código inválido ou expirado. Tente novamente.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _carregando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro na validação: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Entrar no Strider',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              // Logo "S" Minimalista no topo
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF19A94D),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'S',
                  style: TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    fontSize: 22,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _codigoEnviado ? 'Confirme seu Código' : 'Bem-vindo de volta!',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _codigoEnviado
                    ? 'Digite o código de 8 dígitos enviado para o seu e-mail.'
                    : 'Receba um código de acesso no seu e-mail.',
                style: const TextStyle(color: Colors.white60, fontSize: 14),
              ),
              const SizedBox(height: 32),

              // ETAPA 1: Campo de E-mail
              if (!_codigoEnviado) ...[
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'E-mail do Corredor',
                    labelStyle: const TextStyle(color: Colors.white60),
                    filled: true,
                    fillColor: const Color(0xFF1C1C21),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    prefixIcon: const Icon(
                      Icons.email_outlined,
                      color: Color(0xFF19A94D),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF19A94D),
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _carregando ? null : _enviarCodigo,
                    child: _carregando
                        ? const CircularProgressIndicator(color: Colors.black)
                        : const Text(
                            'ENVIAR CÓDIGO POR E-MAIL',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                  ),
                ),
              ] else ...[
                // ETAPA 2: Campo de Validação do Código de 8 Dígitos
                TextField(
                  controller: _codigoController,
                  keyboardType: TextInputType.number,
                  maxLength: _tamanhoCodigo,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    letterSpacing: 5,
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: InputDecoration(
                    hintText: '00000000',
                    hintStyle: const TextStyle(
                      color: Colors.white24,
                      letterSpacing: 5,
                    ),
                    filled: true,
                    fillColor: const Color(0xFF1C1C21),
                    counterText: '',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF19A94D),
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _carregando ? null : _validarCodigoECriarAcesso,
                    child: _carregando
                        ? const CircularProgressIndicator(color: Colors.black)
                        : const Text(
                            'VALIDAR E ENTRAR NO APP',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: TextButton(
                    onPressed: () => setState(() => _codigoEnviado = false),
                    child: const Text(
                      'Reenviar código ou alterar e-mail',
                      style: TextStyle(color: Colors.white60, fontSize: 13),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
