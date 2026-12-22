import '../theme/lifesync_theme.dart';
import '../theme/interactive.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../state/app_controller.dart';

enum _AuthMode { signIn, signUp, resetPassword }

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    required this.authService,
    this.controller,
    this.startWithSignUp = false,
    super.key,
  });

  final AuthService authService;
  final AppController? controller;
  final bool startWithSignUp;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  _AuthMode _mode = _AuthMode.signIn;
  bool _passwordVisible = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _noticeMessage;

  @override
  void initState() {
    super.initState();
    if (widget.startWithSignUp) _mode = _AuthMode.signUp;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Enter your password.';
    if (_mode == _AuthMode.signUp) {
      if (password.length < 7) {
        return 'Password must be at least 7 characters.';
      }
      if (!RegExp(r'[A-Z]').hasMatch(password)) {
        return 'Password must include at least 1 uppercase letter.';
      }
      if (RegExp(r'[0-9]').allMatches(password).length < 2) {
        return 'Password must include at least 2 numbers.';
      }
    }
    return null;
  }

  void _changeMode(_AuthMode mode) {
    setState(() {
      _mode = mode;
      _errorMessage = null;
      _noticeMessage = null;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _noticeMessage = null;
    });

    try {
      LifeSyncAuthUser? user;
      switch (_mode) {
        case _AuthMode.signIn:
          user = await widget.authService.signIn(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
        case _AuthMode.signUp:
          user = await widget.authService.createAccount(
            email: _emailController.text.trim(),
            password: _passwordController.text,
            displayName: _nameController.text.trim(),
          );
        case _AuthMode.resetPassword:
          await widget.authService.sendPasswordResetEmail(
            email: _emailController.text.trim(),
          );
          if (mounted) {
            setState(() {
              _mode = _AuthMode.signIn;
              _noticeMessage =
                  'If an account exists for this email, reset instructions have been sent.';
            });
          }
      }
      if (user != null && mounted) {
        await widget.controller?.setAuthenticatedUser(user);
        if (!mounted) return;
        Navigator.of(context).pop(true);
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => _errorMessage = error.userMessage);
    } catch (_) {
      if (mounted) {
        setState(
            () => _errorMessage = "Could not load your profile. Please retry.");
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSigningUp = _mode == _AuthMode.signUp;
    final isResettingPassword = _mode == _AuthMode.resetPassword;
    final title = switch (_mode) {
      _AuthMode.signIn => 'Welcome back',
      _AuthMode.signUp => 'Create your account',
      _AuthMode.resetPassword => 'Reset your password',
    };
    final subtitle = switch (_mode) {
      _AuthMode.signIn => 'Sign in to continue to LifeSync.',
      _AuthMode.signUp => 'Create an account to get started.',
      _AuthMode.resetPassword =>
        'Enter your email and we will send reset instructions.',
    };

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xff08786f),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.sync,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'LifeSync',
                        style: TextStyle(
                          color: context.tones.primary,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  LifeCard(
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              title,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              subtitle,
                              style: TextStyle(
                                  color: context.tones.onSurfaceVariant),
                            ),
                            if (!widget.authService.isConfigured) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text(
                                  'Firebase Authentication is not configured. '
                                  'Sign in, account creation, and password reset '
                                  'will be unavailable until it is set up.',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            if (isSigningUp) ...[
                              TextFormField(
                                controller: _nameController,
                                textCapitalization: TextCapitalization.words,
                                maxLength: 80,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  labelText: 'Name',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                                validator: (value) {
                                  if (!isSigningUp) return null;
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Enter your name.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 8),
                            ],
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: isResettingPassword
                                  ? TextInputAction.done
                                  : TextInputAction.next,
                              autocorrect: false,
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                              validator: _validateEmail,
                            ),
                            if (!isResettingPassword) ...[
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _passwordController,
                                obscureText: !_passwordVisible,
                                textInputAction: isSigningUp
                                    ? TextInputAction.next
                                    : TextInputAction.done,
                                autocorrect: false,
                                enableSuggestions: false,
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    tooltip: _passwordVisible
                                        ? 'Hide password'
                                        : 'Show password',
                                    onPressed: () => setState(
                                      () =>
                                          _passwordVisible = !_passwordVisible,
                                    ),
                                    icon: Icon(
                                      _passwordVisible
                                          ? Icons.visibility_off
                                          : Icons.visibility,
                                    ),
                                  ),
                                ),
                                validator: _validatePassword,
                              ),
                            ],
                            if (isSigningUp) ...[
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _confirmPasswordController,
                                obscureText: !_passwordVisible,
                                textInputAction: TextInputAction.done,
                                autocorrect: false,
                                enableSuggestions: false,
                                decoration: const InputDecoration(
                                  labelText: 'Confirm password',
                                  prefixIcon: Icon(Icons.lock_outline),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Confirm your password.';
                                  }
                                  if (value != _passwordController.text) {
                                    return 'Passwords do not match.';
                                  }
                                  return null;
                                },
                              ),
                            ],
                            if (_errorMessage != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                _errorMessage!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ],
                            if (_noticeMessage != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                _noticeMessage!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: _isSubmitting ? null : _submit,
                              child: _isSubmitting
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      isSigningUp
                                          ? 'Create account'
                                          : isResettingPassword
                                              ? 'Send reset instructions'
                                              : 'Sign in',
                                    ),
                            ),
                            if (_mode == _AuthMode.signIn) ...[
                              Align(
                                alignment: Alignment.center,
                                child: TextButton(
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => _changeMode(
                                            _AuthMode.resetPassword,
                                          ),
                                  child: const Text('Forgot password?'),
                                ),
                              ),
                              TextButton(
                                onPressed: _isSubmitting
                                    ? null
                                    : () => _changeMode(_AuthMode.signUp),
                                child: const Text('Create an account'),
                              ),
                            ] else if (isSigningUp) ...[
                              TextButton(
                                onPressed: _isSubmitting
                                    ? null
                                    : () => _changeMode(_AuthMode.signIn),
                                child: const Text(
                                    'Already have an account? Sign in'),
                              ),
                            ] else ...[
                              TextButton(
                                onPressed: _isSubmitting
                                    ? null
                                    : () => _changeMode(_AuthMode.signIn),
                                child: const Text('Back to sign in'),
                              ),
                            ],
                            TextButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => Navigator.of(context).pop(false),
                              child: const Text('Continue browsing as guest'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
