import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:josent/features/settings/language_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('nothing chosen on first launch; the choice is kept', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(LanguageCubit(prefs).state, isNull);
    await LanguageCubit(prefs).choose('en');
    expect(LanguageCubit(prefs).state, 'en', reason: 'read back on next launch');
  });

  test('only French and English', () async {
    SharedPreferences.setMockInitialValues({'language': 'de'});
    final c = LanguageCubit(await SharedPreferences.getInstance());
    expect(c.state, isNull);
    await c.choose('de');
    expect(c.state, isNull);
  });

  test('suggests English only to English devices', () {
    expect(LanguageCubit.suggested(const Locale('en', 'CM')), 'en');
    expect(LanguageCubit.suggested(const Locale('fr', 'CM')), 'fr');
    expect(LanguageCubit.suggested(const Locale('es')), 'fr');
  });
}
