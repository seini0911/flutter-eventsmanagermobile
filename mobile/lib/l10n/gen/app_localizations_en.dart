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
}
