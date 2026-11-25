import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class RegisterController {
  final AuthService authService;

  final TextEditingController name = TextEditingController();
  final TextEditingController username = TextEditingController();
  final TextEditingController email = TextEditingController();
  final TextEditingController password = TextEditingController();
  final TextEditingController confirmPassword = TextEditingController();

  bool isLoading = false;

  RegisterController({required this.authService});

  Future<Map<String, dynamic>> register() {
    return authService.registerUser(
      name: name.text.trim(),
      username: username.text.trim(),
      email: email.text,
      password: password.text.trim(),
    );
  }

  void dispose() {
    name.dispose();
    username.dispose();
    email.dispose();
    password.dispose();
    confirmPassword.dispose();
  }
}
