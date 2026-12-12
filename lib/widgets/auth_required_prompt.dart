import 'package:flutter/material.dart';

import '../screens/auth_screen.dart';
import '../services/auth_service.dart';
import '../state/app_controller.dart';

enum _AuthChoice { signIn, signUp, keepBrowsing }

class AuthRequiredPrompt {
  const AuthRequiredPrompt({
    required this.authService,
    required this.controller,
  });

  final AuthService authService;
  final AppController controller;

  Future<bool> requireAuthentication(
    BuildContext context, {
    required String feature,
  }) async {
    if (controller.authenticatedUser != null) return true;

    final choice = await showDialog<_AuthChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Account required'),
        content: Text(
          'Sign in or create an account to $feature. '
          'You can keep browsing without signing in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _AuthChoice.keepBrowsing),
            child: const Text('Keep browsing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _AuthChoice.signIn),
            child: const Text('Sign in'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, _AuthChoice.signUp),
            child: const Text('Sign up'),
          ),
        ],
      ),
    );

    if (!context.mounted) return false;
    if (choice == null || choice == _AuthChoice.keepBrowsing) return false;
    return openAuthentication(
      context,
      startWithSignUp: choice == _AuthChoice.signUp,
    );
  }

  Future<bool> openAuthentication(
    BuildContext context, {
    bool startWithSignUp = false,
  }) async {
    final authenticated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AuthScreen(
          authService: authService,
          controller: controller,
          startWithSignUp: startWithSignUp,
        ),
      ),
    );
    return authenticated == true && controller.authenticatedUser != null;
  }
}
