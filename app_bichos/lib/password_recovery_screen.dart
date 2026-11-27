import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'preferences.dart';
import 'auth_feedback.dart';
import 'ui_components.dart';

class PasswordRecoveryScreen extends StatefulWidget {
  const PasswordRecoveryScreen({super.key, required this.email});

  final String email;

  @override
  State<PasswordRecoveryScreen> createState() => _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState extends State<PasswordRecoveryScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  bool _sending = false;
  bool _sent = false;
  bool _failed = false;

  Future<void> _send() async {
    if (_sending || !_form.currentState!.validate()) return;
    final language = Localizations.localeOf(context).languageCode;
    final auth = FirebaseAuth.instance;
    setState(() {
      _sending = true;
      _failed = false;
      _sent = false;
    });
    try {
      await auth.setLanguageCode(language);
      await auth.sendPasswordResetEmail(email: _email.text.trim());
      _sent = true;
    } on FirebaseAuthException catch (error) {
      // Older projects may return user-not-found when enumeration protection is off.
      _sent = error.code == 'user-not-found';
      _failed = !_sent;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.tr;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Recuperar contraseña', 'Reset password'))),
      body: AuthLayout(
        title: tr('Recupera el acceso', 'Recover access'),
        description: tr(
          'Abre el enlace que recibas por correo para elegir una nueva contraseña.',
          'Open the email link to choose a new password.',
        ),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _email,
                enabled: !_sending,
                validator: (value) => localizedEmailError(context, value),
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(
                  labelText: tr('Correo electrónico', 'Email'),
                ),
                onFieldSubmitted: (_) => _send(),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _sending ? null : _send,
                child: Text(
                  _sending
                      ? tr('Enviando…', 'Sending…')
                      : tr('Enviar enlace', 'Send reset link'),
                ),
              ),
              if (_sent || _failed)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _sent
                          ? tr(
                              'Si el correo corresponde a una cuenta, recibirás un enlace de recuperación.',
                              'If the email belongs to an account, you will receive a reset link.',
                            )
                          : tr(
                              'No pudimos enviar el enlace. Intenta de nuevo.',
                              'Unable to send the link. Try again.',
                            ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
