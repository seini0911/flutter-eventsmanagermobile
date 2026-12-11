import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:josent/app/app.dart';
import 'package:josent/features/settings/language_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_api.dart';

/// Loads the app's real fonts, so text measures as on a device and layout
/// overflows show up in tests.
Future<void> loadFonts() async {
  for (final (family, file) in [('Inter', 'Inter.ttf'), ('Plus Jakarta Sans', 'PlusJakartaSans.ttf')]) {
    final bytes = File('assets/fonts/$file').readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}

/// Starts the whole app on a phone-sized screen against [api].
Future<LanguageCubit> launch(
  WidgetTester tester,
  FakeApi api, {
  Size size = const Size(360, 640),
  Locale device = const Locale('en', 'US'),
  bool reduceMotion = true,
  Map<String, Object> prefs = const {},
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.localeTestValue = device;
  tester.platformDispatcher.localesTestValue = [device];
  if (reduceMotion) {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  }
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  SharedPreferences.setMockInitialValues(prefs);
  final language = LanguageCubit(await SharedPreferences.getInstance());
  await tester.pumpWidget(JosentApp(api: api.api, language: language, location: api.location));
  if (reduceMotion) {
    await settle(tester);
  } else {
    await pumpFor(tester, const Duration(seconds: 1)); // the backdrop animates forever
  }
  return language;
}

/// Lets animations, timers and fake HTTP calls finish.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
  }
  await tester.pumpAndSettle(const Duration(milliseconds: 50));
}

/// Pumps frames for [d]: for screens with endless animations.
Future<void> pumpFor(WidgetTester tester, Duration d) async {
  for (var t = Duration.zero; t < d; t += const Duration(milliseconds: 50)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
