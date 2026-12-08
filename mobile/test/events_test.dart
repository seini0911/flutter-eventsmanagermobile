import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:josent/api/api_error.dart';
import 'package:josent/api/events_api.dart';
import 'package:josent/features/events/event_cubit.dart';
import 'package:josent/features/events/events_cubit.dart';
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
      api = EventsApi(f.client, webBaseUrl: 'https://josent.cm');
    });

    test('a new event needs a title and complete moments', () async {
      final c = NewEventCubit(api);
      await c.submit(type: EventType.dot, title: '  ', parts: [PartDraft(name: 'Dot', when: DateTime(2027))]);
      expect(c.state.problem, NewEventProblem.titleMissing);
      await c.submit(type: EventType.dot, title: 'Dot', parts: const [PartDraft(name: 'Dot')]);
      expect(c.state.problem, NewEventProblem.partIncomplete);
      expect(f.events, isEmpty, reason: 'nothing sent while the form is incomplete');
      await c.submit(type: EventType.dot, title: ' Dot de Brenda ', parts: [
        PartDraft(name: 'Réception', when: DateTime(2027, 2, 14, 19)),
        PartDraft(name: 'Dot', place: 'Bonapriso', when: DateTime(2027, 2, 14, 10)),
      ]);
      expect(c.state.created?.title, 'Dot de Brenda');
      expect(c.state.created?.parts.map((p) => p.name), ['Dot', 'Réception'], reason: 'the programme is in start order');
    });

    test('the event page adds and removes guests and keeps counts current', () async {
      final created = await api.create(type: EventType.wedding, title: 'B & J', parts: [EventPart(name: 'Mariage', startsAt: DateTime(2027))]);
      final changed = <Event>[];
      final c = EventCubit(api, created.id, onChanged: changed.add);
      await c.load();
      expect(c.state.event?.title, 'B & J');
      expect(await c.addGuest(name: 'Paul', places: 2), isNull);
      expect(await c.addGuest(name: 'Anne', phone: '690000002'), isNull);
      expect(c.state.guests.map((g) => g.name), ['Anne', 'Paul'], reason: 'by name');
      expect((await c.addGuest(name: 'Anne bis', phone: '6 90 00 00 02'))?.code, 'guest_exists');
      expect(changed.last.stats.guests, 2);
      expect(api.invitationLink(c.state.guests.first), startsWith('https://josent.cm/i/'));

      f.reply(created.id, 'Paul', status: 'attending', places: 2);
      await c.load();
      expect(c.state.event!.stats.attendingPlaces, 2);
      expect(c.state.event!.stats.replyRate, 0.5);

      expect(await c.removeGuest(c.state.guests.first), isNull);
      expect(c.state.guests.map((g) => g.name), ['Paul']);
      expect(await c.cancel(), isNull);
      expect(c.state.event!.cancelled, isTrue);
    });

    test('a failed load keeps what was shown and says why', () async {
      final list = EventsCubit(api);
      f.offline = true;
      await list.load();
      expect(list.state.status, LoadStatus.failed, reason: 'nothing to show: the error screen');
      f.offline = false;
      await api.create(type: EventType.other, title: 'Fête', parts: [EventPart(name: 'Fête', startsAt: DateTime(2027))]);
      await list.load();
      expect(list.state.status, LoadStatus.ready);
      f.offline = true;
      await list.load();
      expect(list.state.status, LoadStatus.ready, reason: 'still showing the list it had');
      expect(list.state.events.single.title, 'Fête');
      expect(list.state.error, isA<ApiException>().having((e) => e.isNetwork, 'network', isTrue));
      list.reset();
      expect(list.state.status, LoadStatus.loading);
    });
  });

  group('screens', () {
    testWidgets('from an empty Events tab to an event with a guest and a copied link', (tester) async {
      final f = FakeApi();
      await f.signIn();
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
        return null;
      });
      await launch(tester, f, size: const Size(390, 844), prefs: {'language': 'fr'});
      expect(find.text('Bonjour Brenda 👋').evaluate().isNotEmpty || find.textContaining('Brenda').evaluate().isNotEmpty, isTrue);

      await tester.tap(find.text('Événements'));
      await settle(tester);
      expect(find.text('Aucun événement pour l\'instant'), findsOneWidget);

      await tester.tap(find.text('Nouvel événement'));
      await settle(tester);
      // Sending an empty form explains what is missing.
      await tester.ensureVisible(find.text('Créer l\'événement'));
      await tester.tap(find.text('Créer l\'événement'));
      await settle(tester);
      expect(find.text('Donnez un titre à votre événement.'), findsWidgets);

      await tester.ensureVisible(find.text('Dot'));
      await settle(tester);
      await tester.tap(find.text('Dot'));
      await tester.enterText(find.widgetWithText(TextField, 'Ex. Brenda & Junior'), 'Dot de Brenda');
      await settle(tester);
      expect(find.text('Donnez un titre à votre événement.'), findsNothing, reason: 'typing clears the problem');
      await tester.enterText(find.widgetWithText(TextField, 'Ex. Mariage civil'), 'Remise de la dot');
      await tester.enterText(find.widgetWithText(TextField, 'Ex. Mairie de Douala Ier'), 'Bonapriso, Douala');
      await tester.ensureVisible(find.text('Choisir'));
      await settle(tester);
      await tester.tap(find.text('Choisir'));
      await settle(tester);
      await tester.tap(find.text('OK')); // date
      await settle(tester);
      await tester.tap(find.text('OK')); // time
      await settle(tester);
      expect(find.text('Choisir'), findsNothing, reason: 'the chosen date and time replace the button text');
      await tester.ensureVisible(find.text('Créer l\'événement'));
      await tester.tap(find.text('Créer l\'événement'));
      await settle(tester);

      // The event page: title, programme, no guests yet.
      expect(find.text('Dot de Brenda'), findsOneWidget);
      expect(find.text('Remise de la dot'), findsOneWidget);
      expect(f.events.single['type'], 'dot');
      expect(find.textContaining('Ajoutez vos invités'), findsOneWidget);

      await tester.tap(find.text('Ajouter un invité'));
      await settle(tester);
      await tester.tap(find.text('Ajouter'));
      await settle(tester);
      expect(find.text('Entrez le nom de l\'invité.'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Ex. Tante Marie'), 'Tante Marie');
      await tester.enterText(find.widgetWithText(TextField, '6 XX XX XX XX'), '6 90 00 00 07');
      await tester.tap(find.byTooltip('+'));
      await tester.tap(find.byTooltip('+'));
      await tester.tap(find.text('Ajouter'));
      await settle(tester);
      expect(find.text('Tante Marie'), findsOneWidget);
      expect(find.text('En attente'), findsWidgets);
      expect(f.guests['e1']!.single['places'], 3);
      expect(f.guests['e1']!.single['phone'], '+237690000007');

      await tester.tap(find.text('Tante Marie'));
      await settle(tester);
      await tester.tap(find.text('Copier le lien d\'invitation'));
      await settle(tester);
      expect(copied, endsWith('/i/${f.guests['e1']!.single['invite_code']}'));
      expect(find.textContaining('Lien copié'), findsOneWidget);

      // The guest replies on their page while the organiser looks at the event;
      // back on the list, the reply shows.
      f.reply('e1', 'Tante Marie', status: 'attending', places: 2);
      await tester.tap(find.byType(BackButton));
      await settle(tester);
      expect(find.text('Dot de Brenda'), findsOneWidget);
      expect(find.textContaining('1 invité · 1 confirmé'), findsOneWidget);
    });
  });
}
