import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'ui_components.dart';
import 'login_screen.dart';
import 'home_screen.dart';
import 'onboarding/interactive_tour.dart';
import 'onboarding/tour_store.dart';
import 'preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final preferences = AppPreferences(await SharedPreferences.getInstance());
  final tourStore = TourStore();
  final hasSeenTour = await tourStore.hasSeenTour();
  runApp(
    AppBichos(
      hasSavedSession: FirebaseAuth.instance.currentUser != null,
      showTour: !hasSeenTour,
      onTourComplete: tourStore.markSeen,
      preferences: preferences,
    ),
  );
}

class AppBichos extends StatefulWidget {
  const AppBichos({
    super.key,
    this.hasSavedSession = false,
    this.showTour = false,
    this.onTourComplete,
    this.preferences,
  });

  final bool hasSavedSession;
  final bool showTour;
  final Future<void> Function()? onTourComplete;
  final AppPreferences? preferences;

  @override
  State<AppBichos> createState() => _AppBichosState();
}

class _AppBichosState extends State<AppBichos> {
  final _observer = TourRouteObserver();
  late final _preferences = widget.preferences ?? AppPreferences();

  @override
  void dispose() {
    if (widget.preferences == null) _preferences.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _preferences,
    builder: (context, _) => PreferencesScope(
      preferences: _preferences,
      child: MaterialApp(
        onGenerateTitle: (context) =>
            context.tr('Rastreador de Bichos', 'Bug Tracker'),
        debugShowCheckedModeBanner: false,
        theme: bichosTheme(),
        darkTheme: bichosTheme(Brightness.dark),
        themeMode: _preferences.dark ? ThemeMode.dark : ThemeMode.light,
        locale: Locale(_preferences.language),
        supportedLocales: const [Locale('es'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        navigatorObservers: [_observer],
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              textScaler: PreferredTextScaler(
                media.textScaler,
                _preferences.scale,
              ),
            ),
            child: InteractiveTourHost(
              showOnStart: widget.showTour,
              onComplete: widget.onTourComplete,
              child: child!,
            ),
          );
        },
        home: widget.hasSavedSession ? const HomeScreen() : const LoginScreen(),
      ),
    ),
  );
}
