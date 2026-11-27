import 'ui_components.dart';
import 'preferences.dart';
import 'auth_feedback.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  bool _isLoading = false;
  bool _hidePassword = true;
  final _formKey = GlobalKey<FormState>();

  Future<void> _registrarUsuario() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;
    if (_passwordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              "Las contraseñas no coinciden",
              'Passwords do not match',
            ),
          ),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Crea el usuario en Firebase
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      await FirebaseAuth.instance.signOut();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                "Cuenta de investigador creada con éxito",
                'Researcher account created successfully',
              ),
            ),
          ),
        );
        // Cierra la pantalla de registro y vuelve al Login
        Navigator.pop(context);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(authFeedback(context, e))));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Bichos · Investigación', 'Bichos · Research')),
        actions: const [PreferencesButton()],
      ),
      body: AuthLayout(
        title: context.tr('Crea tu cuenta', 'Create your account'),
        description: context.tr(
          'Organiza tus salidas y documenta cada hallazgo.',
          'Organize field trips and document each finding.',
        ),
        child: AutofillGroup(
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _emailController,
                  enabled: !_isLoading,
                  validator: (value) => localizedEmailError(context, value),
                  autofillHints: const [AutofillHints.email],
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: context.tr('Correo electrónico', 'Email'),
                    prefixIcon: Icon(Icons.alternate_email),
                  ),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _passwordController,
                  enabled: !_isLoading,
                  obscureText: _hidePassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: const [AutofillHints.password],
                  validator: (value) => value == null || value.isEmpty
                      ? context.tr(
                          'Escribe tu contraseña',
                          'Enter your password',
                        )
                      : value.length < 6
                      ? context.tr(
                          'Usa al menos 6 caracteres',
                          'Use at least 6 characters',
                        )
                      : null,
                  textInputAction: TextInputAction.next,

                  decoration: InputDecoration(
                    labelText: context.tr('Contraseña', 'Password'),
                    helperText: context.tr(
                      'Al menos 6 caracteres',
                      'At least 6 characters',
                    ),
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _hidePassword
                          ? context.tr('Mostrar contraseña', 'Show password')
                          : context.tr('Ocultar contraseña', 'Hide password'),
                      onPressed: () =>
                          setState(() => _hidePassword = !_hidePassword),
                      icon: Icon(
                        _hidePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _confirmPasswordController,
                  enabled: !_isLoading,
                  obscureText: _hidePassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _registrarUsuario(),
                  validator: (value) => value == null || value.isEmpty
                      ? context.tr(
                          'Confirma tu contraseña',
                          'Confirm your password',
                        )
                      : value != _passwordController.text
                      ? context.tr(
                          'Las contraseñas no coinciden',
                          'Passwords do not match',
                        )
                      : null,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'Confirmar contraseña',
                      'Confirm password',
                    ),
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
                const SizedBox(height: 28),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _registrarUsuario,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.person_add_alt_1),
                  label: Text(
                    _isLoading
                        ? context.tr('Espera un momento…', 'Please wait…')
                        : context.tr('Crear cuenta', 'Sign up'),
                  ),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: _isLoading ? null : () => Navigator.pop(context),
                  child: Text(
                    context.tr(
                      'Ya tengo cuenta. Iniciar sesión',
                      'Already have an account? Sign in',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
