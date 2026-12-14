import 'package:flutter/material.dart';

import 'auth_repository.dart';

String? validateEmail(String? value) {
  final email = (value ?? '').trim();
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
    return 'Enter a valid email address.';
  }
  return null;
}

String? validatePassword(String? value) =>
    (value ?? '').length < 6 ? 'Use at least 6 characters.' : null;

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.repository});
  final AuthRepository repository;
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _emailField = GlobalKey<FormFieldState<String>>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _perform(
    Future<void> Function() action, {
    String? success,
  }) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
      if (mounted) {
        setState(() {
          _message = success;
        });
      }
    } on AuthFailure catch (error) {
      if (mounted) {
        setState(() {
          _message = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Request failed. Check your connection and try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim();
    _perform(
      () => _register
          ? widget.repository.register(email, _password.text)
          : widget.repository.signIn(email, _password.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('FocusNFlow')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  _register ? 'Create your account' : 'Welcome back',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                const Text('Organize your next study session.'),
                const SizedBox(height: 24),
                Form(
                  key: _form,
                  child: Column(
                    children: [
                      TextFormField(
                        key: _emailField,
                        controller: _email,
                        enabled: !_busy,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        textCapitalization: TextCapitalization.none,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          border: OutlineInputBorder(),
                        ),
                        validator: validateEmail,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        enabled: !_busy,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          border: OutlineInputBorder(),
                        ),
                        validator: validatePassword,
                      ),
                      if (_register) ...[
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _confirm,
                          enabled: !_busy,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Confirm password',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) => value != _password.text
                              ? 'Passwords must match.'
                              : null,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (_message != null) ...[
                  Text(_message!, semanticsLabel: _message),
                  const SizedBox(height: 16),
                ],
                if (_busy) const LinearProgressIndicator(),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(_register ? 'Create account' : 'Sign in'),
                ),
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _perform(widget.repository.signInWithGoogle),
                  child: const Text('Continue with Google'),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () {
                          setState(() {
                            _register = !_register;
                            _message = null;
                          });
                        },
                  child: Text(
                    _register
                        ? 'Already have an account? Sign in'
                        : 'Need an account? Register',
                  ),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () {
                          if (!_emailField.currentState!.validate()) return;
                          _perform(
                            () => widget.repository.resetPassword(
                              _email.text.trim(),
                            ),
                            success: 'If an account exists for this email, a password reset email has been sent.',
                          );
                        },
                  child: const Text('Reset password'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class VerificationScreen extends StatefulWidget {
  const VerificationScreen({
    super.key,
    required this.repository,
    required this.account,
  });
  final AuthRepository repository;
  final AuthAccount account;
  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  bool _busy = false;
  String _message =
      'Check your inbox and spam folder. Open the verification link, then return here.';

  Future<void> _perform(Future<void> Function() action, String message) async {
    setState(() {
      _busy = true;
    });
    try {
      await action();
      if (mounted) {
        setState(() {
          _message = message;
        });
      }
    } on AuthFailure catch (error) {
      if (mounted) {
        setState(() {
          _message = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Unable to connect. Please try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verify your email')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(Icons.mark_email_unread_outlined, size: 64),
            const SizedBox(height: 24),
            Text(widget.account.email),
            const SizedBox(height: 16),
            Text(_message),
            const SizedBox(height: 16),
            if (_busy) const LinearProgressIndicator(),
            FilledButton(
              onPressed: _busy
                  ? null
                  : () => _perform(
                      widget.repository.refreshAccount,
                      'Account refreshed. If this screen remains, your email is not verified yet.',
                    ),
              child: const Text('I verified my email'),
            ),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _perform(
                      widget.repository.sendVerification,
                      'Verification email sent.',
                    ),
              child: const Text('Resend verification email'),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _perform(widget.repository.signOut, 'Signed out.'),
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}
