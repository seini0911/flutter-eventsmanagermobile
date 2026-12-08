import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's language, chosen on first launch (screen 1.0) and changeable
/// later. Null until the user has chosen.
class LanguageCubit extends Cubit<String?> {
  LanguageCubit(this._prefs) : super(_valid(_prefs.getString(_key)));

  static const supported = ['fr', 'en'];
  static const _key = 'language';

  final SharedPreferences _prefs;

  /// French unless the device is set to English (Cameroon is bilingual; French is the majority).
  static String suggested(Locale device) => device.languageCode == 'en' ? 'en' : 'fr';

  Future<void> choose(String language) async {
    final l = _valid(language);
    if (l == null) return;
    await _prefs.setString(_key, l);
    emit(l);
  }

  static String? _valid(String? l) => supported.contains(l) ? l : null;
}
