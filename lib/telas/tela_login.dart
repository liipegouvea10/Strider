import 'package:strider/l10n/texto_strider.dart';
import 'package:flutter/material.dart';
import '../ui/strider_ui.dart';
import '../ui/emblema_boas_vindas.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'tela_acesso_perfil.dart';
import 'tela_privacidade.dart';
import '../social/termos_strider.dart';

class TelaLogin extends StatefulWidget {
  final SupabaseClient? cliente;
  const TelaLogin({super.key, this.cliente});

  @override
  State<TelaLogin> createState() => _TelaLoginState();
}

class _TelaLoginState extends State<TelaLogin> {
  static const _tamanhoCodigo = 6;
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
        const SnackBar(
          content: TextoStrider('Por favor, digite um e-mail válido!'),
        ),
      );
      return;
    }

    setState(() => _carregando = true);

    try {
      // Disparo real do código pelo Supabase Auth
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
          backgroundColor: const Color(0xFFFFFFFF),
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

  // Função para validar o código inserido pelo usuário no Supabase
  Future<void> _validarCodigoECriarAcesso() async {
    if (_carregando) return;
    final email = _emailController.text.trim();
    final codigoDigitado = _codigoController.text.trim();

    if (codigoDigitado.length != _tamanhoCodigo ||
        RegExp(r'[^0-9]').hasMatch(codigoDigitado)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'O código precisa ter exatamente $_tamanhoCodigo dígitos.',
          ),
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
            content: TextoStrider(
              'Código inválido ou expirado. Tente novamente.',
            ),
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

  Future<void> _entrarParaRevisao() async {
    if (_carregando) return;
    String email = '', senha = '';
    final credenciais = await showDialog<(String, String)>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const TextoStrider('Acesso para revisão'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                keyboardType: TextInputType.emailAddress,
                onChanged: (value) => email = value.trim(),
                decoration: const InputDecoration(
                  label: TextoStrider('E-mail de revisão'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: (value) => senha = value,
                decoration: const InputDecoration(
                  label: TextoStrider('Senha de revisão'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const TextoStrider('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, (email, senha)),
            child: const TextoStrider('Entrar'),
          ),
        ],
      ),
    );
    if (!mounted || credenciais == null) return;
    final (conta, password) = credenciais;
    if (!conta.contains('@') || password.isEmpty) return;
    setState(() => _carregando = true);
    try {
      final response = await _cliente.auth.signInWithPassword(
        email: conta,
        password: password,
      );
      if (!mounted) return;
      if (response.session == null) throw StateError('Sessão indisponível');
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const TelaAcessoPerfil()),
        (_) => false,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: TextoStrider(
              'Não foi possível entrar. Confira as credenciais de revisão.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const TextoStrider(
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
              const EmblemaBoasVindas(size: 42),
              const SizedBox(height: 16),
              TextoStrider(
                _codigoEnviado ? 'Confirme seu Código' : 'Bem-vindo de volta!',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _codigoEnviado
                    ? mensagemStrider(
                        context,
                        'Digite o código de {count} dígitos enviado para o seu e-mail.',
                        {'count': _tamanhoCodigo},
                      )
                    : mensagemStrider(
                        context,
                        'Receba um código de acesso no seu e-mail.',
                      ),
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
                    label: const TextoStrider('E-mail do Corredor'),
                    labelStyle: const TextStyle(color: Colors.white60),
                    filled: true,
                    fillColor: StriderUI.surfaceRaised,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    prefixIcon: const Icon(
                      Icons.email_outlined,
                      color: StriderUI.activeText,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFFFFF),
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _carregando ? null : _enviarCodigo,
                    child: _carregando
                        ? const CircularProgressIndicator(color: Colors.black)
                        : const TextoStrider(
                            'ENVIAR CÓDIGO POR E-MAIL',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                  ),
                ),
              ] else ...[
                // ETAPA 2: Campo de Validação do Código por e-mail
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
                    hintText: '0' * _tamanhoCodigo,
                    hintStyle: const TextStyle(
                      color: Colors.white24,
                      letterSpacing: 5,
                    ),
                    filled: true,
                    fillColor: StriderUI.surfaceRaised,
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
                      backgroundColor: const Color(0xFFFFFFFF),
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _carregando ? null : _validarCodigoECriarAcesso,
                    child: _carregando
                        ? const CircularProgressIndicator(color: Colors.black)
                        : const TextoStrider(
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
                    child: const TextoStrider(
                      'Reenviar código ou alterar e-mail',
                      style: TextStyle(color: Colors.white60, fontSize: 13),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Wrap(
                children: [
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const TelaPrivacidade(),
                      ),
                    ),
                    child: const TextoStrider('Política de Privacidade'),
                  ),
                  TextButton(
                    onPressed: () => abrirPaginaLegal(context, 'termos'),
                    child: const TextoStrider('Termos de Uso'),
                  ),
                  if (!_codigoEnviado)
                    TextButton(
                      onPressed: _carregando ? null : _entrarParaRevisao,
                      child: const TextoStrider('Acesso para revisão'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
