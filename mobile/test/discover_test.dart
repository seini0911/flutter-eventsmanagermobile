import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:josent/api/events_api.dart';
import 'package:josent/features/discover/discover_cubit.dart';
import 'package:josent/features/discover/location.dart';
import 'package:josent/features/events/new_event_cubit.dart';

import 'support/app_harness.dart';
import 'support/fake_api.dart';

void main() {
  setUpAll(loadFonts);

  group('cubits', () {
    late FakeApi f;
    late EventsApi api;
    setUp(() async {
      f = FakeApi();
      await f.signIn();
      api = EventsApi(f.client);
      f.addPublicEvent('p1', 'Concert à Akwa', km: 2);
      f.addPublicEvent('p2', 'Festival de Kribi', city: 'kribi', km: 140);
    });

    test('near me: from the device position, else the profile city, else everywhere', () async {
      final c = DiscoverCubit(api, f.location);
      await c.load(profileCity: 'Douala');
      expect(c.state.origin, Origin.device);
      expect(f.lastDiscover, {'lat': '4.05', 'lng': '9.7'});
      expect(c.state.near.map((e) => e.title), ['Concert à Akwa']);
      expect(c.state.elsewhere.map((e) => e.title), ['Festival de Kribi']);

      // Location refused: the profile's city, matched without accents or case.
      f.location.result = const LocationResult.failed(LocationIssue.denied);
      await c.locate(profileCity: 'yaounde');
      expect(c.state.origin, Origin.city);
      expect(c.state.cityName, 'Yaoundé');
      expect(c.state.issue, LocationIssue.denied);
      expect(f.lastDiscover, {'city': 'yaounde'});

      // An unknown city: everywhere, by date.
      await c.locate(profileCity: 'Atlantis');
      expect(c.state.origin, Origin.none);
      expect(f.lastDiscover, isEmpty);
      expect(c.state.near, hasLength(2), reason: 'without an origin, every event is listed together');

      await c.search(' festival ');
      expect(f.lastDiscover, {'q': 'festival'});
      expect(c.state.events.map((e) => e.title), ['Festival de Kribi']);
      await c.filter(EventType.wedding);
      expect(f.lastDiscover, {'type': 'wedding', 'q': 'festival'});
    });

    test('a public event needs a city, and a capacity must be a number', () async {
      final c = NewEventCubit(api);
      final parts = [PartDraft(name: 'Concert', when: DateTime(2027, 3, 1, 18))];
      await c.submit(type: EventType.other, title: 'Fête', parts: parts, isPublic: true);
      expect(c.state.problem, NewEventProblem.cityMissing);
      await c.submit(type: EventType.other, title: 'Fête', parts: parts, isPublic: true, city: 'douala', capacity: 'beaucoup');
      expect(c.state.problem, NewEventProblem.capacityInvalid);
      expect(f.events, isEmpty);
      await c.submit(type: EventType.other, title: 'Fête', parts: parts, isPublic: true, city: 'douala', capacity: '1 500', at: (lat: 4.1, lng: 9.7));
      final sent = jsonDecode(f.requests.last.body) as Map<String, dynamic>;
      expect(sent, containsPair('visibility', 'public'));
      expect(sent, containsPair('city', 'douala'));
      expect(sent, containsPair('capacity', 1500));
      expect(sent, containsPair('lat', 4.1));
      expect(c.state.created?.isPublic, isTrue);
      expect(c.state.created?.city?.name, 'Douala');
    });
  });

  group('screens', () {
    testWidgets('discover near me, join with two places, find it under "J\'y participe", then leave', (tester) async {
      final f = FakeApi();
      await f.signIn();
      f.addPublicEvent('p1', 'Concert à Akwa', km: 2, capacity: 10, going: 3);
      f.addPublicEvent('p2', 'Festival de Kribi', city: 'kribi', km: 140);
      await launch(tester, f, size: const Size(390, 844), prefs: {'language': 'fr'});

      // Home: the events around me.
      await tester.ensureVisible(find.text('Près de vous'));
      await settle(tester);
      expect(find.text('Concert à Akwa'), findsOneWidget);
      await tester.tap(find.text('Tout voir'));
      await settle(tester);

      // Discover: near me first, then elsewhere.
      expect(find.text('Événements près de vous'), findsOneWidget);
      expect(find.text('Autour de votre position'), findsOneWidget);
      expect(find.text('Ailleurs au Cameroun'), findsOneWidget);
      expect(find.textContaining('à 2 km'), findsOneWidget);
      expect(find.text('7 places restantes'), findsOneWidget);

      await tester.tap(find.text('Concert à Akwa'));
      await settle(tester);
      expect(find.text('3 participants'), findsOneWidget);
      expect(find.text('Par Awa'), findsOneWidget);

      await tester.tap(find.text('Je participe'));
      await settle(tester);
      expect(find.text('Combien serez-vous ?'), findsOneWidget);
      await tester.tap(find.byTooltip('Une place de plus'));
      await settle(tester);
      await tester.tap(find.text('Confirmer'));
      await settle(tester);
      expect(f.attendance['p1'], containsPair('rsvp_places', 2));
      expect(find.textContaining('Vous participez'), findsOneWidget);
      expect(find.textContaining('2 places réservées'), findsOneWidget);
      expect(find.text('5 participants'), findsOneWidget, reason: 'the count follows');

      // The Events tab lists it among the events I attend.
      await tester.tap(find.text('Événements'));
      await settle(tester);
      await tester.tap(find.text("J'y participe"));
      await settle(tester);
      expect(find.text('Concert à Akwa'), findsOneWidget);
      expect(find.text('Confirmé'), findsOneWidget);

      await tester.tap(find.text('Concert à Akwa'));
      await settle(tester);
      await tester.tap(find.text('Je ne viens plus'));
      await settle(tester);
      expect(f.attendance['p1'], containsPair('rsvp_status', 'declined'));
      expect(find.text('Je participe'), findsOneWidget);
    });

    testWidgets('without location, the profile city is used and location can be asked again', (tester) async {
      final f = FakeApi();
      await f.signIn();
      f.location.result = const LocationResult.failed(LocationIssue.denied);
      f.addPublicEvent('p1', 'Concert à Akwa', km: 0.4);
      await launch(tester, f, size: const Size(390, 844), prefs: {'language': 'fr'});
      await tester.ensureVisible(find.text('Près de vous'));
      await settle(tester);
      await tester.tap(find.text('Tout voir'));
      await settle(tester);
      expect(find.text('Autour de Douala'), findsOneWidget);
      expect(f.lastDiscover, {'city': 'douala'});
      expect(find.textContaining('tout près'), findsOneWidget);

      f.location.result = const LocationResult.found((lat: 4.0, lng: 9.7));
      await tester.tap(find.text('Utiliser ma position'));
      await settle(tester);
      expect(find.text('Autour de votre position'), findsOneWidget);
      expect(f.lastDiscover, {'lat': '4.0', 'lng': '9.7'});
    });

    testWidgets('a private invitation to my number is answered in the app', (tester) async {
      final f = FakeApi();
      await f.signIn();
      f.addInvitation('invite2345ab', 'Mariage de Junior', places: 3);
      await launch(tester, f, size: const Size(390, 844), prefs: {'language': 'fr'});
      await tester.tap(find.text('Événements'));
      await settle(tester);
      await tester.tap(find.text("J'y participe"));
      await settle(tester);
      expect(find.text('Invitation'), findsOneWidget);
      expect(find.text('En attente'), findsOneWidget);

      await tester.tap(find.text('Mariage de Junior'));
      await settle(tester);
      expect(find.text('VOTRE INVITATION'), findsOneWidget);
      expect(find.text('Table 7'), findsOneWidget);
      await tester.ensureVisible(find.text('Je serai là'));
      await tester.tap(find.byTooltip('Une place de moins'));
      await settle(tester);
      await tester.tap(find.text('Je serai là'));
      await settle(tester);
      expect(f.invitations['invite2345ab']!['guest'], containsPair('rsvp_places', 2));
      expect(find.text('Réponse enregistrée.'), findsOneWidget);
    });

    testWidgets('a full event cannot be joined', (tester) async {
      final f = FakeApi();
      await f.signIn();
      f.addPublicEvent('p1', 'Gala complet', km: 3, capacity: 5, going: 5);
      await launch(tester, f, size: const Size(390, 844), prefs: {'language': 'fr'});
      await tester.ensureVisible(find.text('Près de vous'));
      await settle(tester);
      await tester.tap(find.text('Gala complet'));
      await settle(tester);
      expect(find.text('Complet'), findsWidgets);
      expect(find.text('Je participe'), findsNothing);
    });
  });
}
