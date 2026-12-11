import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:josent/api/models.dart';
import 'package:josent/features/auth/code_page.dart' show deviceName;

import 'support/app_harness.dart';
import 'support/fake_api.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).first);
  await tester.tap(find.text(text).first);
  await settle(tester);
}

void main() {
  setUpAll(loadFonts);

  testWidgets('first launch to home in English, then French from the profile, then sign out', (tester) async {
    final f = FakeApi();
    final language = await launch(tester, f);

    // 1.0: nothing chosen yet; an English device suggests English, and the page previews the choice.
    expect(language.state, isNull);
    expect(find.text('Welcome'), findsOneWidget);
    await tapText(tester, 'Français');
    expect(find.text('Bienvenue'), findsOneWidget);
    expect(find.text('Continuer'), findsOneWidget);
    await tapText(tester, 'English');
    await tapText(tester, 'Continue');
    expect(language.state, 'en');

    // 1.1
    expect(find.text('Create, invite, celebrate.'), findsOneWidget);
    await tapText(tester, 'Get started');

    // 1.2: the button waits for a full number; the operator is hinted.
    expect(find.text("What's your number?"), findsOneWidget);
    expect(find.text('Step 1 of 3'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Phone number \(\+237\)')), findsOneWidget, reason: 'screen readers name the field');
    await tester.enterText(find.byType(TextField), '677451289');
    await settle(tester);
    expect(find.text('6 77 45 12 89'), findsOneWidget);
    expect(find.text('MTN detected'), findsOneWidget);
    await tapText(tester, 'WhatsApp');
    await tapText(tester, 'Get the code');
    expect(f.codesSent.single, {'phone': '+237677451289', 'language': 'en', 'channel': 'whatsapp'});

    // 1.3: a wrong code is refused; the right one signs in.
    expect(find.text('Enter the code'), findsOneWidget);
    expect(find.text('Sent by WhatsApp to +237 6 77 45 12 89'), findsOneWidget);
    expect(find.textContaining('Resend the code in'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('6-digit code')), findsOneWidget, reason: 'the hidden input stays reachable');
    await tester.enterText(find.byType(TextField), '000000');
    await settle(tester);
    expect(find.text('Wrong or expired code.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await settle(tester);
    expect(f.requests.where((r) => r.url.path == '/v1/auth/otp/verify').last.body, contains('"device":"${deviceName()}"'));

    // 1.4: a new user is onboarded.
    expect(find.text("Let's get to know you"), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Full name')), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Brenda Ateba');
    await settle(tester);
    expect(find.text('BA'), findsOneWidget, reason: 'the avatar follows the name');
    await tapText(tester, 'Douala');
    await tapText(tester, 'Rent out my hall');
    await tapText(tester, 'Organise an event');
    await tapText(tester, "Let's go");
    expect(f.user!['name'], 'Brenda Ateba');
    expect(f.user!['city'], 'Douala');
    expect(f.user!['intents'], ['organise', 'rent_hall']);
    expect(f.user!['language'], 'en');

    // 1.5
    expect(find.textContaining('Brenda 👋'), findsOneWidget);
    expect(find.text('Quick actions'), findsOneWidget);
    expect(find.text('Douala'), findsOneWidget);

    // Tabs not built yet say so.
    await tapText(tester, 'Studio');
    expect(find.text('Coming soon'), findsOneWidget);

    // Profile: switching to French changes the app and the account's language.
    await tapText(tester, 'Profile');
    expect(find.text('+237 6 77 45 12 89'), findsOneWidget);
    // The preferences, then signing out, are further down the page.
    await tester.ensureVisible(find.text('FR'));
    await settle(tester);
    await tapText(tester, 'FR');
    await tester.ensureVisible(find.text('Se déconnecter'));
    await settle(tester);
    expect(find.text('Se déconnecter'), findsOneWidget);
    expect(f.user!['language'], 'fr');
    expect(language.state, 'fr');

    await tapText(tester, 'Se déconnecter');
    expect(find.text('Créez, invitez, célébrez.'), findsOneWidget);
    expect(await f.store.readTokens(), isNull);
  });

  testWidgets('a returning user skips the language page and onboarding', (tester) async {
    final f = FakeApi();
    await f.api.requestCode('677451289', language: 'fr', channel: CodeChannel.sms);
    await f.api.verify('+237677451289', '123456', device: 't');
    await f.api.updateProfile(name: 'Brenda Ateba', language: 'fr');
    await launch(tester, f, device: const Locale('fr', 'CM'), prefs: {'language': 'fr'});
    expect(find.textContaining('Brenda 👋'), findsOneWidget);
    expect(find.text('Actions rapides'), findsOneWidget);
  });

  testWidgets('skipping onboarding still records the language', (tester) async {
    final f = FakeApi();
    await launch(tester, f, device: const Locale('fr', 'CM'));
    expect(find.text('Bienvenue'), findsOneWidget, reason: 'a French device suggests French');
    await tapText(tester, 'Continuer');
    await tapText(tester, 'Commencer');
    await tester.enterText(find.byType(TextField), '699000001');
    await settle(tester);
    expect(find.text('Orange détecté'), findsOneWidget);
    await tapText(tester, 'Recevoir le code');
    expect(f.codesSent.single['channel'], 'sms');
    await tester.enterText(find.byType(TextField), '123456');
    await settle(tester);
    await tapText(tester, 'Passer');
    expect(f.user!['onboarded_at'], isNotNull);
    expect(f.user!['language'], 'fr');
    expect(find.text('Actions rapides'), findsOneWidget);
  });

  testWidgets('an invalid number and no network are explained', (tester) async {
    final f = FakeApi();
    await launch(tester, f, prefs: {'language': 'fr'});
    await tapText(tester, 'Commencer');
    await tester.enterText(find.byType(TextField), '677451289');
    await settle(tester);
    f.offline = true;
    await tapText(tester, 'Recevoir le code');
    expect(find.text('Connexion impossible. Vérifiez votre réseau et réessayez.'), findsOneWidget);
    expect(find.text('Quel est votre numéro ?'), findsOneWidget, reason: 'stays on the page');
  });

  testWidgets('the welcome page language switch applies at once', (tester) async {
    final f = FakeApi();
    final language = await launch(tester, f, prefs: {'language': 'fr'});
    expect(find.text('Créez, invitez, célébrez.'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Changer de langue: EN'));
    await settle(tester);
    expect(find.text('Create, invite, celebrate.'), findsOneWidget);
    expect(language.state, 'en');
  });

  testWidgets('with animations on, pages transition without errors', (tester) async {
    final f = FakeApi();
    await launch(tester, f, reduceMotion: false, size: const Size(412, 880));
    await tester.tap(find.text('Continue'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Create, invite, celebrate.'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text("What's your number?"), findsOneWidget, reason: 'mid-transition, the new page is on screen');
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Create, invite, celebrate.'), findsNothing);
  });
}
