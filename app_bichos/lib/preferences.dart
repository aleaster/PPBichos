import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppPreferences extends ChangeNotifier {
  AppPreferences([this._store]);

  final SharedPreferences? _store;

  bool get dark => _dark ?? _store?.getBool('darkMode') ?? false;
  String get language => _language ?? _store?.getString('language') ?? 'es';
  double get scale => _scale ?? _store?.getDouble('fontScale') ?? 1;
  bool? _dark;
  String? _language;
  double? _scale;

  void setDark(bool value) {
    _dark = value;
    _store?.setBool('darkMode', value);
    notifyListeners();
  }

  void setLanguage(String value) {
    _language = value;
    _store?.setString('language', value);
    notifyListeners();
  }

  void setScale(double value) {
    _scale = value;
    _store?.setDouble('fontScale', value);
    notifyListeners();
  }
}

extension AppLanguage on BuildContext {
  String tr(String spanish, String english) =>
      Localizations.maybeLocaleOf(this)?.languageCode == 'en'
      ? english
      : spanish;
}

class PreferencesButton extends StatelessWidget {
  const PreferencesButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: context.tr('Preferencias', 'Preferences'),
      icon: const Icon(Icons.settings_outlined),
      onPressed: () => Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => const PreferencesScreen()),
      ),
    );
  }
}

class PreferencesScope extends InheritedWidget {
  const PreferencesScope({
    super.key,
    required this.preferences,
    required super.child,
  });

  final AppPreferences preferences;

  static AppPreferences of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<PreferencesScope>()!
      .preferences;

  @override
  bool updateShouldNotify(PreferencesScope oldWidget) => true;
}

class PreferencesScreen extends StatelessWidget {
  const PreferencesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final preferences = PreferencesScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Preferencias', 'Preferences'))),
      body: ListView(
        children: [
          SwitchListTile(
            title: Text(context.tr('Modo oscuro', 'Dark mode')),
            value: preferences.dark,
            onChanged: preferences.setDark,
          ),
          ListTile(
            title: Text(context.tr('Idioma', 'Language')),
            subtitle: DropdownButton<String>(
              isExpanded: true,
              value: preferences.language,
              onChanged: (value) {
                if (value != null) preferences.setLanguage(value);
              },
              items: const [
                DropdownMenuItem(value: 'es', child: Text('Español')),
                DropdownMenuItem(value: 'en', child: Text('English')),
              ],
            ),
          ),
          ListTile(
            title: Text(context.tr('Tamaño de fuente', 'Font size')),
            subtitle: DropdownButton<double>(
              isExpanded: true,
              value: preferences.scale,
              onChanged: (value) {
                if (value != null) preferences.setScale(value);
              },
              items: [
                DropdownMenuItem(
                  value: .9,
                  child: Text(context.tr('Pequeño', 'Small')),
                ),
                DropdownMenuItem(
                  value: 1,
                  child: Text(context.tr('Normal', 'Default')),
                ),
                DropdownMenuItem(
                  value: 1.25,
                  child: Text(context.tr('Grande', 'Large')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PreferredTextScaler extends TextScaler {
  const PreferredTextScaler(this.system, this.factor);

  final TextScaler system;
  final double factor;

  @override
  double scale(double fontSize) => system.scale(fontSize) * factor;

  @override
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is PreferredTextScaler &&
      other.system == system &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(system, factor);
}
