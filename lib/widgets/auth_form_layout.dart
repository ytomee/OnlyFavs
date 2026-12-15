import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class AuthFormLayout extends StatelessWidget {
  const AuthFormLayout({
    super.key,
    required this.formKey,
    required this.title,
    required this.subtitle,
    required this.headerSpacing,
    required this.children,
    required this.footerPrompt,
    required this.footerAction,
    required this.onFooterPressed,
    this.bottomSpacing = 0,
  });

  final GlobalKey<FormState> formKey;
  final String title;
  final String subtitle;
  final double headerSpacing;
  final List<Widget> children;
  final String footerPrompt;
  final String footerAction;
  final VoidCallback onFooterPressed;
  final double bottomSpacing;

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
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
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.black,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 15, color: AppTheme.grey),
                  ),
                  SizedBox(height: headerSpacing),
                  ...children,
                  const SizedBox(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        footerPrompt,
                        style: const TextStyle(
                          color: AppTheme.grey,
                          fontSize: 14,
                        ),
                      ),
                      TextButton(
                        onPressed: onFooterPressed,
                        child: Text(
                          footerAction,
                          style: const TextStyle(
                            color: AppTheme.primaryRed,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (bottomSpacing > 0) SizedBox(height: bottomSpacing),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
