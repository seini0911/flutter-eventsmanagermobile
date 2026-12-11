import 'package:intl/intl.dart';

import '../../api/api_error.dart';
import '../../api/events_api.dart';
import '../../l10n/gen/app_localizations.dart';

/// "sam. 14 févr. · 10:00" in the app's language.
String shortWhen(DateTime d, String locale) => '${DateFormat.MMMEd(locale).format(d)} · ${DateFormat.Hm(locale).format(d)}';

/// "samedi 14 février 2027" in the app's language.
String longDay(DateTime d, String locale) => DateFormat.yMMMMEEEEd(locale).format(d);

String time(DateTime d, String locale) => DateFormat.Hm(locale).format(d);

String typeLabel(L10n t, EventType type) => t.eventType(type.name);

String rsvpLabel(L10n t, RsvpStatus s) => switch (s) {
  RsvpStatus.pending => t.rsvpPending,
  RsvpStatus.attending => t.rsvpAttending,
  RsvpStatus.declined => t.rsvpDeclined,
};

/// What to tell the organiser when an events call fails.
String eventsErrorText(L10n t, ApiException e) => switch (e.code) {
  'network' => t.errorNetwork,
  'guest_exists' => t.guestExists,
  'invalid_request' => e.message.isNotEmpty ? e.message : t.errorGeneric,
  'event_cancelled' => t.eventCancelledBanner,
  'event_full' => t.eventFull,
  _ => t.errorGeneric,
};

/// "févr." / "Feb".
String monthShort(DateTime d, String locale) => DateFormat.MMM(locale).format(d).replaceAll('.', '');
