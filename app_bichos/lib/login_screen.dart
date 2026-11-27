import 'ui_components.dart';
import 'preferences.dart';
import 'password_recovery_screen.dart';
import 'auth_feedback.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'register_screen.dart';
import 'home_screen.dart';
import 'onboarding/interactive_tour.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _hidePassword = true;
  final _formKey = GlobalKey<FormState>();

  Future<void> _autenticarUsuario() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
    });

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                "Sesión iniciada correctamente",
                'Signed in successfully',
              ),
            ),
          ),
        );

        // CÓDIGO NUEVO: Navegar a la pantalla principal y eliminar el Login del historial
        interactiveTour.action('login.entered');
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomeScreen()),
        );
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

  Future<void> _continuarSinSesion() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      final auth = FirebaseAuth.instance;
      if (auth.currentUser != null) await auth.signOut();
      if (!mounted) return;

      interactiveTour.action('login.entered');
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'No se pudo cerrar la sesión anterior. Intenta de nuevo.',
              'Unable to sign out of the previous session. Try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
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
        title: context.tr('Bienvenido de nuevo', 'Welcome back'),
        description: context.tr(
          'Explora, identifica y registra la biodiversidad de tu entorno.',
          'Explore, identify, and record biodiversity around you.',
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
                      : null,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _autenticarUsuario(),
                  decoration: InputDecoration(
                    labelText: context.tr('Contraseña', 'Password'),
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
                TextButton(
                  onPressed: _isLoading
                      ? null
                      : () => Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PasswordRecoveryScreen(
                              email: _emailController.text.trim(),
                            ),
                          ),
                        ),
                  child: Text(
                    context.tr('Olvidé mi contraseña', 'Forgot my password'),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _autenticarUsuario,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.login),
                  label: Text(
                    _isLoading
                        ? context.tr('Espera un momento…', 'Please wait…')
                        : context.tr('Iniciar sesión', 'Sign in'),
                  ),
                ),
                const SizedBox(height: 16),
                TourAnchor(
                  id: 'login.guest',
                  child: OutlinedButton.icon(
                    onPressed: _isLoading ? null : _continuarSinSesion,
                    icon: const Icon(Icons.phone_android),
                    label: Text(
                      context.tr('Continuar sin sesión', 'Continue as a guest'),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr(
                    'Puedes guardar reportes y bitácoras sin conexión. Al iniciar sesión, los datos de invitado se vincularán a esa cuenta para enviarlos.',
                    'You can save reports and notebooks offline. When you sign in, guest data will be linked to your account for upload.',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: _isLoading
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RegisterScreen(),
                          ),
                        ),
                  child: Text(
                    context.tr(
                      '¿No tienes cuenta? Crear cuenta',
                      'Need an account? Sign up',
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _isLoading ? null : () => interactiveTour.start(),
                  icon: const Icon(Icons.help_outline),
                  label: Text(
                    context.tr(
                      'Ver guía paso a paso',
                      'Open step-by-step guide',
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
