import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'preferences.dart';
import 'ui_components.dart';

// Firebase's SDK attaches the reCAPTCHA Enterprise assessment when enabled.
// Identity Platform enforces the assessment for all clients at the project level.
String authFeedback(BuildContext context, FirebaseAuthException error) {
  final tr = context.tr;
  final code = error.code.toLowerCase();
  if (code.contains('captcha') || code == 'invalid-app-credential') {
    return tr(
      'No se pudo verificar la protección contra bots. Intenta de nuevo.',
      'Bot protection verification failed. Please try again.',
    );
  }
  return switch (code) {
    'network-request-failed' => tr(
      'Revisa tu conexión e inténtalo de nuevo.',
      'Check your connection and try again.',
    ),
    'too-many-requests' => tr(
      'Demasiados intentos. Vuelve a intentarlo más tarde.',
      'Too many attempts. Try again later.',
    ),
    'email-already-in-use' => tr(
      'Este correo ya está en uso.',
      'This email is already in use.',
    ),
    'weak-password' => tr(
      'Elige una contraseña más segura.',
      'Choose a stronger password.',
    ),
    'invalid-credential' || 'wrong-password' || 'user-not-found' => tr(
      'El correo o la contraseña son incorrectos.',
      'The email or password is incorrect.',
    ),
    _ => tr(
      'No se pudo completar la solicitud. Intenta de nuevo.',
      'Unable to complete the request. Try again.',
    ),
  };
}

String? localizedEmailError(BuildContext context, String? value) {
  final error = validateEmail(value);
  if (error == null) return null;
  return value == null || value.trim().isEmpty
      ? context.tr(error, 'Enter your email')
      : context.tr(error, 'Enter a valid email');
}
