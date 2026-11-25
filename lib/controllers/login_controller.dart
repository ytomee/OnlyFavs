import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class LoginController {
  final AuthService authService;
  final email = TextEditingController();
  final password = TextEditingController();
  bool isLoading = false;

  LoginController({required this.authService});

  Future<Map<String, dynamic>> login() {
    return authService.login(email: email.text, password: password.text.trim());
  }

  void dispose() {
    email.dispose();
    password.dispose();
  }
}
