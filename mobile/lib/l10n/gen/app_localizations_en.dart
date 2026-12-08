// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get languageTitle => 'Welcome';

  @override
  String get languageSubtitle => 'Choose your language';

  @override
  String get languageFrench => 'Français';

  @override
  String get languageFrenchHint => 'Continuer en français';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageEnglishHint => 'Continue in English';

  @override
  String get languageNote => 'You can change it anytime in Profile';

  @override
  String get continueAction => 'Continue';

  @override
  String get languageSwitchLabel => 'Change language';

  @override
  String get welcomeHeadline => 'Create, invite, celebrate.';

  @override
  String get welcomeBody =>
      'Invitations, flyers, halls, providers and guests: your whole event in one place, paid with MTN MoMo or Orange Money.';

  @override
  String get welcomeStart => 'Get started';

  @override
  String get welcomeSignIn => 'I already have an account · Sign in';

  @override
  String get welcomeGuestNote => 'Guests don\'t need an account';

  @override
  String get welcomeCardInvitation => 'INVITATION';

  @override
  String get welcomeCardDate => '14 · 02 · 2027';

  @override
  String get welcomeChipRsvp => 'RSVP confirmed';

  @override
  String get welcomeChipWhatsapp => 'Ready for WhatsApp Status';

  @override
  String stepOf(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get back => 'Back';

  @override
  String get phoneTitle => 'What\'s your number?';

  @override
  String get phoneBody =>
      'We\'ll send you a 6-digit code. No password to remember.';

  @override
  String get phoneLabel => 'Phone number';

  @override
  String get phoneHint => '6 XX XX XX XX';

  @override
  String operatorDetected(String operator) {
    return '$operator detected';
  }

  @override
  String get channelLabel => 'Receive the code by';

  @override
  String get channelSms => 'SMS';

  @override
  String get channelWhatsapp => 'WhatsApp';

  @override
  String get phonePrivacy =>
      'Your number is your login and is used for your MoMo / Orange Money payments. It is never shared.';

  @override
  String get phoneSubmit => 'Get the code';

  @override
  String get phoneTerms =>
      'By continuing, you accept the Terms of Use and the Privacy Policy.';

  @override
  String get codeTitle => 'Enter the code';

  @override
  String codeSentBy(String channel, String phone) {
    return 'Sent by $channel to $phone';
  }

  @override
  String get codeEdit => 'Change';

  @override
  String get codeLabel => '6-digit code';

  @override
  String codeResendIn(String time) {
    return 'Resend the code in $time';
  }

  @override
  String get codeResend => 'Resend the code';

  @override
  String get codeResent => 'New code sent';

  @override
  String get codeByWhatsapp => 'Get it by WhatsApp';

  @override
  String get codeBySms => 'Get it by SMS';

  @override
  String get codeLockNote =>
      'After 5 wrong attempts, sign-in is blocked for 15 min.';

  @override
  String get codeVerify => 'Verify';

  @override
  String get keypadDelete => 'Delete';

  @override
  String get profileStepTitle => 'Let\'s get to know you';

  @override
  String get profileStepBody => 'This personalises your home screen.';

  @override
  String get profileVerified => 'Number verified';

  @override
  String get profileSkip => 'Skip';

  @override
  String get profileName => 'Full name';

  @override
  String get profileNameHint => 'e.g. Brenda Ateba';

  @override
  String get profileCity => 'City';

  @override
  String get profileIntentsLabel => 'I\'M HERE TO…';

  @override
  String get intentOrganise => 'Organise an event';

  @override
  String get intentRentHall => 'Rent out my hall';

  @override
  String get intentProvideServices => 'Offer my services';

  @override
  String get intentInstitution => 'An institution';

  @override
  String get profileSubmit => 'Let\'s go';

  @override
  String greetingMorning(String name) {
    return 'Good morning $name';
  }

  @override
  String greetingEvening(String name) {
    return 'Good evening $name';
  }

  @override
  String get homeNoEventTitle => 'Your first event';

  @override
  String get homeNoEventBody =>
      'Wedding, birthday, dowry, funeral… Create it, invite your loved ones and follow the replies here.';

  @override
  String get homeCreateEvent => 'Create an event';

  @override
  String get quickActions => 'Quick actions';

  @override
  String get quickDesign => 'Create a design';

  @override
  String get quickNewEvent => 'New event';

  @override
  String get quickFindHall => 'Find a hall';

  @override
  String get quickProviders => 'Providers';

  @override
  String get todoTitle => 'To do';

  @override
  String get todoEmpty => 'Nothing to do yet. Your tasks will appear here.';

  @override
  String get tabHome => 'Home';

  @override
  String get tabStudio => 'Studio';

  @override
  String get tabEvents => 'Events';

  @override
  String get tabVenues => 'Halls & Providers';

  @override
  String get tabProfile => 'Profile';

  @override
  String get comingSoonTitle => 'Coming soon';

  @override
  String get comingSoonBody =>
      'This part of JOSENT arrives in a coming release.';

  @override
  String get profileLanguage => 'Language';

  @override
  String get profileSignOut => 'Sign out';

  @override
  String get profilePhone => 'Phone';

  @override
  String get profileNoName => 'No name';

  @override
  String get errorNetwork =>
      'Can\'t connect. Check your network and try again.';

  @override
  String get errorInvalidPhone =>
      'Enter a valid Cameroonian number, e.g. 6 77 45 12 89.';

  @override
  String get errorInvalidCode => 'Wrong or expired code.';

  @override
  String errorRateLimited(String time) {
    return 'Too many attempts. Try again in $time.';
  }

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get eventsTitle => 'My events';

  @override
  String get eventsEmptyTitle => 'No events yet';

  @override
  String get eventsEmptyBody =>
      'Create your first event: programme, guests and replies in one place.';

  @override
  String get eventsNew => 'New event';

  @override
  String get eventsLoadError => 'Couldn\'t load your events.';

  @override
  String get retry => 'Try again';

  @override
  String eventType(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'wedding': 'Wedding',
      'dot': 'Dowry',
      'birthday': 'Birthday',
      'baptism': 'Baptism',
      'funeral': 'Funeral',
      'corporate': 'Corporate',
      'other': 'Other',
    });
    return '$_temp0';
  }

  @override
  String eventGuestCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count guests',
      one: '1 guest',
      zero: 'No guests',
    );
    return '$_temp0';
  }

  @override
  String eventAttendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count attending',
      one: '1 attending',
      zero: 'no confirmations',
    );
    return '$_temp0';
  }

  @override
  String get eventCancelled => 'Cancelled';

  @override
  String get newEventType => 'Type of event';

  @override
  String get newEventName => 'Title';

  @override
  String get newEventNameHint => 'E.g. Brenda & Junior';

  @override
  String get newEventMessage => 'A word for your guests (optional)';

  @override
  String get newEventMessageHint =>
      'E.g. We would be delighted to celebrate with you.';

  @override
  String get newEventProgramme => 'Programme';

  @override
  String get newEventProgrammeHint =>
      'Each moment has its own place and time: dowry, town hall, church, reception…';

  @override
  String get newEventPartName => 'Moment';

  @override
  String get newEventPartNameHint => 'E.g. Civil wedding';

  @override
  String get newEventPartPlace => 'Place';

  @override
  String get newEventPartPlaceHint => 'E.g. Douala 1st district town hall';

  @override
  String get newEventPartWhen => 'Date and time';

  @override
  String get newEventPickWhen => 'Choose';

  @override
  String get newEventAddPart => 'Add a moment';

  @override
  String get newEventRemovePart => 'Remove this moment';

  @override
  String get newEventCreate => 'Create the event';

  @override
  String get newEventTitleRequired => 'Give your event a title.';

  @override
  String get newEventPartRequired =>
      'Each moment needs a name, a date and a time.';

  @override
  String get eventProgramme => 'Programme';

  @override
  String get eventGuests => 'Guests';

  @override
  String get eventAddGuest => 'Add a guest';

  @override
  String get eventGuestsEmpty =>
      'Add your guests: each one gets their own invitation link.';

  @override
  String get statReplies => 'Replies';

  @override
  String get statAttending => 'Attending';

  @override
  String get statPending => 'Waiting';

  @override
  String get statDeclined => 'Declined';

  @override
  String get rsvpPending => 'Waiting';

  @override
  String get rsvpAttending => 'Attending';

  @override
  String get rsvpDeclined => 'Declined';

  @override
  String placesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seats',
      one: '1 seat',
    );
    return '$_temp0';
  }

  @override
  String get guestName => 'Guest\'s name';

  @override
  String get guestNameHint => 'E.g. Aunt Marie';

  @override
  String get guestPhone => 'Phone (optional)';

  @override
  String get guestPlaces => 'Seats';

  @override
  String get guestAdd => 'Add';

  @override
  String get guestNameRequired => 'Enter the guest\'s name.';

  @override
  String get guestExists => 'This number is already invited.';

  @override
  String guestAdded(String name) {
    return '$name is invited.';
  }

  @override
  String get copyInvitation => 'Copy the invitation link';

  @override
  String get invitationCopied =>
      'Link copied. Paste it into WhatsApp or a text message.';

  @override
  String get removeGuest => 'Remove the guest';

  @override
  String guestNote(String note) {
    return 'Note: $note';
  }

  @override
  String get cancelEvent => 'Cancel the event';

  @override
  String get cancelEventBody =>
      'Your guests will see that the event is cancelled and can no longer reply.';

  @override
  String get keepEvent => 'Keep it';

  @override
  String get eventCancelledBanner => 'This event is cancelled.';
}
