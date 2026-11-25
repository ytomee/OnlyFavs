import 'package:flutter/material.dart';

import '../controllers/register_controller.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/primary_button.dart';

class RegisterScreen extends StatefulWidget {
  final AuthService authService;

  const RegisterScreen({super.key, required this.authService});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  late final RegisterController _controller;

  @override
  void initState() {
    super.initState();
    _controller = RegisterController(authService: widget.authService);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goToLogin() {
    // Deixa apenas a página inicial e a página de login na pilha.
    // Funciona quer tenhas vindo da página inicial ou do login.
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/login',
      (route) => route.isFirst,
    );
  }

  Future<void> _register() async {
    if (_controller.isLoading || !_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _controller.isLoading = true);
    final result = await _controller.register();
    if (!mounted) return;
    setState(() => _controller.isLoading = false);

    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Conta criada com sucesso.')),
      );
      _goToLogin();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Não foi possível criar a conta.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                      tooltip: 'Voltar',
                    ),
                    const SizedBox(height: 24),
                    const Center(
                      child: Text(
                        'OnlyFavs',
                        style: TextStyle(
                          color: AppTheme.primaryRed,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 48),
                    const Text(
                      'Criar conta',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.black,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Junta-te ao OnlyFavs',
                      style: TextStyle(fontSize: 15, color: AppTheme.grey),
                    ),
                    const SizedBox(height: 32),
                    CustomTextField(
                      controller: _controller.name,
                      label: 'Nome',
                      emptyMessage: 'Introduz o teu nome.',
                      hintText: 'John Doe',
                      prefixIcon: Icons.person_outline,
                    ),
                    const SizedBox(height: 18),
                    CustomTextField(
                      controller: _controller.username,
                      label: 'Nome de utilizador',
                      emptyMessage: 'Introduz o teu nome de utilizador.',
                      hintText: '@username',
                      prefixIcon: Icons.alternate_email,
                    ),
                    const SizedBox(height: 18),
                    CustomTextField(
                      controller: _controller.email,
                      label: 'Email',
                      emptyMessage: 'Introduz o teu email.',
                      validator: CustomTextField.validateEmail,
                      hintText: 'tu@exemplo.com',
                      prefixIcon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 18),
                    CustomTextField(
                      controller: _controller.password,
                      label: 'Palavra-passe',
                      emptyMessage: 'Introduz a tua palavra-passe.',
                      hintText: 'Insere a palavra-passe',
                      prefixIcon: Icons.lock_outline,
                      obscureText: true,
                    ),
                    const SizedBox(height: 18),
                    CustomTextField(
                      controller: _controller.confirmPassword,
                      label: 'Confirmar palavra-passe',
                      emptyMessage: 'Confirma a tua palavra-passe.',
                      validator: (value) =>
                          value == _controller.password.text.trim()
                          ? null
                          : 'As palavras-passe não coincidem.',
                      hintText: 'Repete a palavra-passe',
                      prefixIcon: Icons.lock_outline,
                      obscureText: true,
                    ),
                    const SizedBox(height: 28),
                    PrimaryButton(
                      text: _controller.isLoading
                          ? 'A criar conta...'
                          : 'Criar conta',
                      onPressed: _controller.isLoading ? null : _register,
                    ),
                    const SizedBox(height: 28),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Já tens conta? ',
                          style: TextStyle(color: AppTheme.grey, fontSize: 14),
                        ),
                        TextButton(
                          onPressed: _goToLogin,
                          child: const Text(
                            'Login',
                            style: TextStyle(
                              color: AppTheme.primaryRed,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
