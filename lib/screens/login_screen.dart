import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_form_layout.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/primary_button.dart';

class LoginScreen extends StatefulWidget {
  final AuthService authService;

  const LoginScreen({super.key, required this.authService});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    final result = await widget.authService.login(
      email: _email.text,
      password: _password.text.trim(),
    );
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Não foi possível entrar.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => AuthFormLayout(
    formKey: _formKey,
    title: 'Bem-vindo outra vez!',
    subtitle: 'Inicia sessão na tua conta OnlyFavs',
    headerSpacing: 36,
    footerPrompt: 'Não tens conta? ',
    footerAction: 'Criar conta',
    onFooterPressed: () => Navigator.pushNamed(context, '/register'),
    children: [
      CustomTextField(
        controller: _email,
        label: 'Email',
        emptyMessage: 'Introduz o teu email.',
        validator: CustomTextField.validateEmail,
        hintText: 'tu@exemplo.com',
        prefixIcon: Icons.email_outlined,
        keyboardType: TextInputType.emailAddress,
      ),
      const SizedBox(height: 20),
      CustomTextField(
        controller: _password,
        label: 'Palavra-passe',
        emptyMessage: 'Introduz a tua palavra-passe.',
        hintText: 'Insere a palavra-passe',
        prefixIcon: Icons.lock_outline,
        obscureText: true,
      ),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'A recuperação de palavra-passe ainda não está disponível.',
                ),
              ),
            );
          },
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          child: const Text(
            'Esqueceste-te da palavra-passe?',
            style: TextStyle(
              color: AppTheme.primaryRed,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
      const SizedBox(height: 20),
      PrimaryButton(text: 'LOGIN', onPressed: _isLoading ? null : _login),
    ],
  );
}
