import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../widgets/auth_form_layout.dart';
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
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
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
    if (_isLoading || !_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    final result = await widget.authService.registerUser(
      name: _name.text.trim(),
      username: _username.text.trim(),
      email: _email.text,
      password: _password.text.trim(),
    );
    if (!mounted) return;
    setState(() => _isLoading = false);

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
  Widget build(BuildContext context) => AuthFormLayout(
    formKey: _formKey,
    title: 'Criar conta',
    subtitle: 'Junta-te ao OnlyFavs',
    headerSpacing: 32,
    footerPrompt: 'Já tens conta? ',
    footerAction: 'Login',
    onFooterPressed: _goToLogin,
    bottomSpacing: 20,
    children: [
      CustomTextField(
        controller: _name,
        label: 'Nome',
        emptyMessage: 'Introduz o teu nome.',
        hintText: 'John Doe',
        prefixIcon: Icons.person_outline,
      ),
      const SizedBox(height: 18),
      CustomTextField(
        controller: _username,
        label: 'Nome de utilizador',
        emptyMessage: 'Introduz o teu nome de utilizador.',
        hintText: '@username',
        prefixIcon: Icons.alternate_email,
      ),
      const SizedBox(height: 18),
      CustomTextField(
        controller: _email,
        label: 'Email',
        emptyMessage: 'Introduz o teu email.',
        validator: CustomTextField.validateEmail,
        hintText: 'tu@exemplo.com',
        prefixIcon: Icons.email_outlined,
        keyboardType: TextInputType.emailAddress,
      ),
      const SizedBox(height: 18),
      CustomTextField(
        controller: _password,
        label: 'Palavra-passe',
        emptyMessage: 'Introduz a tua palavra-passe.',
        hintText: 'Insere a palavra-passe',
        prefixIcon: Icons.lock_outline,
        obscureText: true,
      ),
      const SizedBox(height: 18),
      CustomTextField(
        controller: _confirmPassword,
        label: 'Confirmar palavra-passe',
        emptyMessage: 'Confirma a tua palavra-passe.',
        validator: (value) => value == _password.text.trim()
            ? null
            : 'As palavras-passe não coincidem.',
        hintText: 'Repete a palavra-passe',
        prefixIcon: Icons.lock_outline,
        obscureText: true,
      ),
      const SizedBox(height: 28),
      PrimaryButton(
        text: 'Criar conta',
        onPressed: _isLoading ? null : _register,
      ),
    ],
  );
}
