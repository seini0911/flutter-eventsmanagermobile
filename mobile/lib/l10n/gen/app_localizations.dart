import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @languageTitle.
  ///
  /// In fr, this message translates to:
  /// **'Bienvenue'**
  String get languageTitle;

  /// No description provided for @languageSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez votre langue'**
  String get languageSubtitle;

  /// No description provided for @languageFrench.
  ///
  /// In fr, this message translates to:
  /// **'Français'**
  String get languageFrench;

  /// No description provided for @languageFrenchHint.
  ///
  /// In fr, this message translates to:
  /// **'Continuer en français'**
  String get languageFrenchHint;

  /// No description provided for @languageEnglish.
  ///
  /// In fr, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageEnglishHint.
  ///
  /// In fr, this message translates to:
  /// **'Continue in English'**
  String get languageEnglishHint;

  /// No description provided for @languageNote.
  ///
  /// In fr, this message translates to:
  /// **'Modifiable à tout moment dans Profil'**
  String get languageNote;

  /// No description provided for @continueAction.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get continueAction;

  /// No description provided for @languageSwitchLabel.
  ///
  /// In fr, this message translates to:
  /// **'Changer de langue'**
  String get languageSwitchLabel;

  /// No description provided for @welcomeHeadline.
  ///
  /// In fr, this message translates to:
  /// **'Créez, invitez, célébrez.'**
  String get welcomeHeadline;

  /// No description provided for @welcomeBody.
  ///
  /// In fr, this message translates to:
  /// **'Faire-part, flyers, salles, prestataires et invités : tout votre événement au même endroit, payé par MTN MoMo ou Orange Money.'**
  String get welcomeBody;

  /// No description provided for @welcomeStart.
  ///
  /// In fr, this message translates to:
  /// **'Commencer'**
  String get welcomeStart;

  /// No description provided for @welcomeSignIn.
  ///
  /// In fr, this message translates to:
  /// **'J\'ai déjà un compte · Se connecter'**
  String get welcomeSignIn;

  /// No description provided for @welcomeGuestNote.
  ///
  /// In fr, this message translates to:
  /// **'Aucun compte nécessaire pour les invités'**
  String get welcomeGuestNote;

  /// No description provided for @welcomeCardInvitation.
  ///
  /// In fr, this message translates to:
  /// **'INVITATION'**
  String get welcomeCardInvitation;

  /// No description provided for @welcomeCardDate.
  ///
  /// In fr, this message translates to:
  /// **'14 · 02 · 2027'**
  String get welcomeCardDate;

  /// No description provided for @welcomeChipRsvp.
  ///
  /// In fr, this message translates to:
  /// **'RSVP confirmé'**
  String get welcomeChipRsvp;

  /// No description provided for @welcomeChipWhatsapp.
  ///
  /// In fr, this message translates to:
  /// **'Prêt pour WhatsApp Status'**
  String get welcomeChipWhatsapp;

  /// No description provided for @stepOf.
  ///
  /// In fr, this message translates to:
  /// **'Étape {step} sur {total}'**
  String stepOf(int step, int total);

  /// No description provided for @back.
  ///
  /// In fr, this message translates to:
  /// **'Retour'**
  String get back;

  /// No description provided for @phoneTitle.
  ///
  /// In fr, this message translates to:
  /// **'Quel est votre numéro ?'**
  String get phoneTitle;

  /// No description provided for @phoneBody.
  ///
  /// In fr, this message translates to:
  /// **'Nous vous envoyons un code à 6 chiffres. Pas de mot de passe à retenir.'**
  String get phoneBody;

  /// No description provided for @phoneLabel.
  ///
  /// In fr, this message translates to:
  /// **'Numéro de téléphone'**
  String get phoneLabel;

  /// No description provided for @phoneHint.
  ///
  /// In fr, this message translates to:
  /// **'6 XX XX XX XX'**
  String get phoneHint;

  /// No description provided for @operatorDetected.
  ///
  /// In fr, this message translates to:
  /// **'{operator} détecté'**
  String operatorDetected(String operator);

  /// No description provided for @channelLabel.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir le code par'**
  String get channelLabel;

  /// No description provided for @channelSms.
  ///
  /// In fr, this message translates to:
  /// **'SMS'**
  String get channelSms;

  /// No description provided for @channelWhatsapp.
  ///
  /// In fr, this message translates to:
  /// **'WhatsApp'**
  String get channelWhatsapp;

  /// No description provided for @phonePrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Votre numéro sert d\'identifiant et pour vos paiements MoMo / Orange Money. Il n\'est jamais partagé.'**
  String get phonePrivacy;

  /// No description provided for @phoneSubmit.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir le code'**
  String get phoneSubmit;

  /// No description provided for @phoneTerms.
  ///
  /// In fr, this message translates to:
  /// **'En continuant, vous acceptez les Conditions d\'utilisation et la Politique de confidentialité.'**
  String get phoneTerms;

  /// No description provided for @codeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Entrez le code'**
  String get codeTitle;

  /// No description provided for @codeSentBy.
  ///
  /// In fr, this message translates to:
  /// **'Envoyé par {channel} au {phone}'**
  String codeSentBy(String channel, String phone);

  /// No description provided for @codeEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get codeEdit;

  /// No description provided for @codeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Code à 6 chiffres'**
  String get codeLabel;

  /// No description provided for @codeResendIn.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer le code dans {time}'**
  String codeResendIn(String time);

  /// No description provided for @codeResend.
  ///
  /// In fr, this message translates to:
  /// **'Renvoyer le code'**
  String get codeResend;

  /// No description provided for @codeResent.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau code envoyé'**
  String get codeResent;

  /// No description provided for @codeByWhatsapp.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir par WhatsApp'**
  String get codeByWhatsapp;

  /// No description provided for @codeBySms.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir par SMS'**
  String get codeBySms;

  /// No description provided for @codeLockNote.
  ///
  /// In fr, this message translates to:
  /// **'Après 5 essais incorrects, la connexion est bloquée 15 min.'**
  String get codeLockNote;

  /// No description provided for @codeVerify.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier'**
  String get codeVerify;

  /// No description provided for @keypadDelete.
  ///
  /// In fr, this message translates to:
  /// **'Effacer'**
  String get keypadDelete;

  /// No description provided for @profileStepTitle.
  ///
  /// In fr, this message translates to:
  /// **'Faisons connaissance'**
  String get profileStepTitle;

  /// No description provided for @profileStepBody.
  ///
  /// In fr, this message translates to:
  /// **'Ces informations personnalisent votre accueil.'**
  String get profileStepBody;

  /// No description provided for @profileVerified.
  ///
  /// In fr, this message translates to:
  /// **'Numéro vérifié'**
  String get profileVerified;

  /// No description provided for @profileSkip.
  ///
  /// In fr, this message translates to:
  /// **'Passer'**
  String get profileSkip;

  /// No description provided for @profileName.
  ///
  /// In fr, this message translates to:
  /// **'Nom complet'**
  String get profileName;

  /// No description provided for @profileNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. Brenda Ateba'**
  String get profileNameHint;

  /// No description provided for @profileCity.
  ///
  /// In fr, this message translates to:
  /// **'Ville'**
  String get profileCity;

  /// No description provided for @profileIntentsLabel.
  ///
  /// In fr, this message translates to:
  /// **'JE SUIS ICI POUR…'**
  String get profileIntentsLabel;

  /// No description provided for @intentOrganise.
  ///
  /// In fr, this message translates to:
  /// **'Organiser un événement'**
  String get intentOrganise;

  /// No description provided for @intentRentHall.
  ///
  /// In fr, this message translates to:
  /// **'Louer ma salle'**
  String get intentRentHall;

  /// No description provided for @intentProvideServices.
  ///
  /// In fr, this message translates to:
  /// **'Proposer mes services'**
  String get intentProvideServices;

  /// No description provided for @intentInstitution.
  ///
  /// In fr, this message translates to:
  /// **'Une institution'**
  String get intentInstitution;

  /// No description provided for @profileSubmit.
  ///
  /// In fr, this message translates to:
  /// **'C\'est parti'**
  String get profileSubmit;

  /// No description provided for @greetingMorning.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour {name}'**
  String greetingMorning(String name);

  /// No description provided for @greetingEvening.
  ///
  /// In fr, this message translates to:
  /// **'Bonsoir {name}'**
  String greetingEvening(String name);

  /// No description provided for @homeNoEventTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre premier événement'**
  String get homeNoEventTitle;

  /// No description provided for @homeNoEventBody.
  ///
  /// In fr, this message translates to:
  /// **'Mariage, anniversaire, dot, obsèques… Créez-le, invitez vos proches et suivez les réponses ici.'**
  String get homeNoEventBody;

  /// No description provided for @homeCreateEvent.
  ///
  /// In fr, this message translates to:
  /// **'Créer un événement'**
  String get homeCreateEvent;

  /// No description provided for @quickActions.
  ///
  /// In fr, this message translates to:
  /// **'Actions rapides'**
  String get quickActions;

  /// No description provided for @quickDesign.
  ///
  /// In fr, this message translates to:
  /// **'Créer un design'**
  String get quickDesign;

  /// No description provided for @quickNewEvent.
  ///
  /// In fr, this message translates to:
  /// **'Nouvel événement'**
  String get quickNewEvent;

  /// No description provided for @quickFindHall.
  ///
  /// In fr, this message translates to:
  /// **'Trouver une salle'**
  String get quickFindHall;

  /// No description provided for @quickProviders.
  ///
  /// In fr, this message translates to:
  /// **'Prestataires'**
  String get quickProviders;

  /// No description provided for @todoTitle.
  ///
  /// In fr, this message translates to:
  /// **'À faire'**
  String get todoTitle;

  /// No description provided for @todoEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Rien à faire pour l\'instant. Vos tâches apparaîtront ici.'**
  String get todoEmpty;

  /// No description provided for @tabHome.
  ///
  /// In fr, this message translates to:
  /// **'Accueil'**
  String get tabHome;

  /// No description provided for @tabStudio.
  ///
  /// In fr, this message translates to:
  /// **'Studio'**
  String get tabStudio;

  /// No description provided for @tabEvents.
  ///
  /// In fr, this message translates to:
  /// **'Événements'**
  String get tabEvents;

  /// No description provided for @tabVenues.
  ///
  /// In fr, this message translates to:
  /// **'Salles'**
  String get tabVenues;

  /// No description provided for @tabProfile.
  ///
  /// In fr, this message translates to:
  /// **'Profil'**
  String get tabProfile;

  /// No description provided for @comingSoonTitle.
  ///
  /// In fr, this message translates to:
  /// **'Bientôt disponible'**
  String get comingSoonTitle;

  /// No description provided for @comingSoonBody.
  ///
  /// In fr, this message translates to:
  /// **'Cette partie de JOSENT arrive dans une prochaine version.'**
  String get comingSoonBody;

  /// No description provided for @profileLanguage.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get profileLanguage;

  /// No description provided for @profileSignOut.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter'**
  String get profileSignOut;

  /// No description provided for @profilePhone.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone'**
  String get profilePhone;

  /// No description provided for @profileNoName.
  ///
  /// In fr, this message translates to:
  /// **'Sans nom'**
  String get profileNoName;

  /// No description provided for @errorNetwork.
  ///
  /// In fr, this message translates to:
  /// **'Connexion impossible. Vérifiez votre réseau et réessayez.'**
  String get errorNetwork;

  /// No description provided for @errorInvalidPhone.
  ///
  /// In fr, this message translates to:
  /// **'Entrez un numéro camerounais valide, ex. 6 77 45 12 89.'**
  String get errorInvalidPhone;

  /// No description provided for @errorInvalidCode.
  ///
  /// In fr, this message translates to:
  /// **'Code incorrect ou expiré.'**
  String get errorInvalidCode;

  /// No description provided for @errorRateLimited.
  ///
  /// In fr, this message translates to:
  /// **'Trop d\'essais. Réessayez dans {time}.'**
  String errorRateLimited(String time);

  /// No description provided for @errorGeneric.
  ///
  /// In fr, this message translates to:
  /// **'Une erreur est survenue. Réessayez.'**
  String get errorGeneric;

  /// No description provided for @eventsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mes événements'**
  String get eventsTitle;

  /// No description provided for @eventsEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun événement pour l\'instant'**
  String get eventsEmptyTitle;

  /// No description provided for @eventsEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Créez votre premier événement : programme, invités et réponses au même endroit.'**
  String get eventsEmptyBody;

  /// No description provided for @eventsNew.
  ///
  /// In fr, this message translates to:
  /// **'Nouvel événement'**
  String get eventsNew;

  /// No description provided for @eventsLoadError.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de charger vos événements.'**
  String get eventsLoadError;

  /// No description provided for @retry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get retry;

  /// No description provided for @eventType.
  ///
  /// In fr, this message translates to:
  /// **'{type, select, wedding{Mariage} dot{Dot} birthday{Anniversaire} baptism{Baptême} funeral{Obsèques} corporate{Entreprise} other{Autre}}'**
  String eventType(String type);

  /// No description provided for @eventGuestCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun invité} =1{1 invité} other{{count} invités}}'**
  String eventGuestCount(int count);

  /// No description provided for @eventAttendingCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{aucune confirmation} =1{1 confirmé} other{{count} confirmés}}'**
  String eventAttendingCount(int count);

  /// No description provided for @eventCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Annulé'**
  String get eventCancelled;

  /// No description provided for @newEventType.
  ///
  /// In fr, this message translates to:
  /// **'Type d\'événement'**
  String get newEventType;

  /// No description provided for @newEventName.
  ///
  /// In fr, this message translates to:
  /// **'Titre'**
  String get newEventName;

  /// No description provided for @newEventNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. Brenda & Junior'**
  String get newEventNameHint;

  /// No description provided for @newEventMessage.
  ///
  /// In fr, this message translates to:
  /// **'Un mot pour vos invités (facultatif)'**
  String get newEventMessage;

  /// No description provided for @newEventMessageHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. Nous serions heureux de vous compter parmi nous.'**
  String get newEventMessageHint;

  /// No description provided for @newEventProgramme.
  ///
  /// In fr, this message translates to:
  /// **'Programme'**
  String get newEventProgramme;

  /// No description provided for @newEventProgrammeHint.
  ///
  /// In fr, this message translates to:
  /// **'Chaque moment a son lieu et son heure : dot, mairie, église, réception…'**
  String get newEventProgrammeHint;

  /// No description provided for @newEventPartName.
  ///
  /// In fr, this message translates to:
  /// **'Moment'**
  String get newEventPartName;

  /// No description provided for @newEventPartNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. Mariage civil'**
  String get newEventPartNameHint;

  /// No description provided for @newEventPartPlace.
  ///
  /// In fr, this message translates to:
  /// **'Lieu'**
  String get newEventPartPlace;

  /// No description provided for @newEventPartPlaceHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. Mairie de Douala Ier'**
  String get newEventPartPlaceHint;

  /// No description provided for @newEventPartWhen.
  ///
  /// In fr, this message translates to:
  /// **'Date et heure'**
  String get newEventPartWhen;

  /// No description provided for @newEventPickWhen.
  ///
  /// In fr, this message translates to:
  /// **'Choisir'**
  String get newEventPickWhen;

  /// No description provided for @newEventAddPart.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un moment'**
  String get newEventAddPart;

  /// No description provided for @newEventRemovePart.
  ///
  /// In fr, this message translates to:
  /// **'Retirer ce moment'**
  String get newEventRemovePart;

  /// No description provided for @newEventCreate.
  ///
  /// In fr, this message translates to:
  /// **'Créer l\'événement'**
  String get newEventCreate;

  /// No description provided for @newEventTitleRequired.
  ///
  /// In fr, this message translates to:
  /// **'Donnez un titre à votre événement.'**
  String get newEventTitleRequired;

  /// No description provided for @newEventPartRequired.
  ///
  /// In fr, this message translates to:
  /// **'Chaque moment a besoin d\'un nom, d\'une date et d\'une heure.'**
  String get newEventPartRequired;

  /// No description provided for @eventProgramme.
  ///
  /// In fr, this message translates to:
  /// **'Programme'**
  String get eventProgramme;

  /// No description provided for @eventGuests.
  ///
  /// In fr, this message translates to:
  /// **'Invités'**
  String get eventGuests;

  /// No description provided for @eventAddGuest.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un invité'**
  String get eventAddGuest;

  /// No description provided for @eventGuestsEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez vos invités : chacun reçoit son propre lien d\'invitation.'**
  String get eventGuestsEmpty;

  /// No description provided for @statReplies.
  ///
  /// In fr, this message translates to:
  /// **'Réponses'**
  String get statReplies;

  /// No description provided for @statAttending.
  ///
  /// In fr, this message translates to:
  /// **'Confirmés'**
  String get statAttending;

  /// No description provided for @statPending.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get statPending;

  /// No description provided for @statDeclined.
  ///
  /// In fr, this message translates to:
  /// **'Déclinés'**
  String get statDeclined;

  /// No description provided for @rsvpPending.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get rsvpPending;

  /// No description provided for @rsvpAttending.
  ///
  /// In fr, this message translates to:
  /// **'Confirmé'**
  String get rsvpAttending;

  /// No description provided for @rsvpDeclined.
  ///
  /// In fr, this message translates to:
  /// **'Décliné'**
  String get rsvpDeclined;

  /// No description provided for @placesCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 place} other{{count} places}}'**
  String placesCount(int count);

  /// No description provided for @guestName.
  ///
  /// In fr, this message translates to:
  /// **'Nom de l\'invité'**
  String get guestName;

  /// No description provided for @guestNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. Tante Marie'**
  String get guestNameHint;

  /// No description provided for @guestPhone.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone (facultatif)'**
  String get guestPhone;

  /// No description provided for @guestPlaces.
  ///
  /// In fr, this message translates to:
  /// **'Places'**
  String get guestPlaces;

  /// No description provided for @guestAdd.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get guestAdd;

  /// No description provided for @guestNameRequired.
  ///
  /// In fr, this message translates to:
  /// **'Entrez le nom de l\'invité.'**
  String get guestNameRequired;

  /// No description provided for @guestExists.
  ///
  /// In fr, this message translates to:
  /// **'Ce numéro est déjà invité.'**
  String get guestExists;

  /// No description provided for @guestAdded.
  ///
  /// In fr, this message translates to:
  /// **'{name} est invité(e).'**
  String guestAdded(String name);

  /// No description provided for @copyInvitation.
  ///
  /// In fr, this message translates to:
  /// **'Copier le lien d\'invitation'**
  String get copyInvitation;

  /// No description provided for @invitationCopied.
  ///
  /// In fr, this message translates to:
  /// **'Lien copié. Collez-le dans WhatsApp ou un SMS.'**
  String get invitationCopied;

  /// No description provided for @removeGuest.
  ///
  /// In fr, this message translates to:
  /// **'Retirer l\'invité'**
  String get removeGuest;

  /// No description provided for @guestNote.
  ///
  /// In fr, this message translates to:
  /// **'Note : {note}'**
  String guestNote(String note);

  /// No description provided for @cancelEvent.
  ///
  /// In fr, this message translates to:
  /// **'Annuler l\'événement'**
  String get cancelEvent;

  /// No description provided for @cancelEventBody.
  ///
  /// In fr, this message translates to:
  /// **'Vos invités verront que l\'événement est annulé et ne pourront plus répondre.'**
  String get cancelEventBody;

  /// No description provided for @keepEvent.
  ///
  /// In fr, this message translates to:
  /// **'Garder'**
  String get keepEvent;

  /// No description provided for @eventCancelledBanner.
  ///
  /// In fr, this message translates to:
  /// **'Cet événement est annulé.'**
  String get eventCancelledBanner;

  /// No description provided for @tabVenuesFull.
  ///
  /// In fr, this message translates to:
  /// **'Salles et prestataires'**
  String get tabVenuesFull;

  /// No description provided for @eventsEyebrow.
  ///
  /// In fr, this message translates to:
  /// **'Votre espace'**
  String get eventsEyebrow;

  /// No description provided for @eventsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Organisez, invitez, suivez les réponses.'**
  String get eventsSubtitle;

  /// No description provided for @eventsStatUpcoming.
  ///
  /// In fr, this message translates to:
  /// **'À venir'**
  String get eventsStatUpcoming;

  /// No description provided for @eventsStatGuests.
  ///
  /// In fr, this message translates to:
  /// **'Invités'**
  String get eventsStatGuests;

  /// No description provided for @eventsStatConfirmed.
  ///
  /// In fr, this message translates to:
  /// **'Confirmés'**
  String get eventsStatConfirmed;

  /// No description provided for @eventsTabOrganising.
  ///
  /// In fr, this message translates to:
  /// **'J\'organise'**
  String get eventsTabOrganising;

  /// No description provided for @eventsTabAttending.
  ///
  /// In fr, this message translates to:
  /// **'J\'y participe'**
  String get eventsTabAttending;

  /// No description provided for @attendingEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune participation pour l\'instant'**
  String get attendingEmptyTitle;

  /// No description provided for @attendingEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Les événements publics que vous rejoignez et les invitations envoyées à votre numéro apparaissent ici.'**
  String get attendingEmptyBody;

  /// No description provided for @byHost.
  ///
  /// In fr, this message translates to:
  /// **'Par {name}'**
  String byHost(String name);

  /// No description provided for @badgePublic.
  ///
  /// In fr, this message translates to:
  /// **'Public'**
  String get badgePublic;

  /// No description provided for @badgePrivate.
  ///
  /// In fr, this message translates to:
  /// **'Privé'**
  String get badgePrivate;

  /// No description provided for @badgeInvitation.
  ///
  /// In fr, this message translates to:
  /// **'Invitation'**
  String get badgeInvitation;

  /// No description provided for @discoverEyebrow.
  ///
  /// In fr, this message translates to:
  /// **'Découvrir'**
  String get discoverEyebrow;

  /// No description provided for @discoverTitle.
  ///
  /// In fr, this message translates to:
  /// **'Événements près de vous'**
  String get discoverTitle;

  /// No description provided for @discoverFromDevice.
  ///
  /// In fr, this message translates to:
  /// **'Autour de votre position'**
  String get discoverFromDevice;

  /// No description provided for @discoverFromCity.
  ///
  /// In fr, this message translates to:
  /// **'Autour de {city}'**
  String discoverFromCity(String city);

  /// No description provided for @discoverEverywhere.
  ///
  /// In fr, this message translates to:
  /// **'Partout au Cameroun'**
  String get discoverEverywhere;

  /// No description provided for @discoverSearchHint.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher un événement, une ville…'**
  String get discoverSearchHint;

  /// No description provided for @discoverUseLocation.
  ///
  /// In fr, this message translates to:
  /// **'Utiliser ma position'**
  String get discoverUseLocation;

  /// No description provided for @discoverLocationOff.
  ///
  /// In fr, this message translates to:
  /// **'Activez la localisation pour voir ce qui se passe autour de vous.'**
  String get discoverLocationOff;

  /// No description provided for @discoverLocationDenied.
  ///
  /// In fr, this message translates to:
  /// **'Autorisez la localisation dans les réglages pour voir ce qui se passe autour de vous.'**
  String get discoverLocationDenied;

  /// No description provided for @discoverOpenSettings.
  ///
  /// In fr, this message translates to:
  /// **'Réglages'**
  String get discoverOpenSettings;

  /// No description provided for @discoverAllTypes.
  ///
  /// In fr, this message translates to:
  /// **'Tout'**
  String get discoverAllTypes;

  /// No description provided for @discoverNear.
  ///
  /// In fr, this message translates to:
  /// **'Près de vous'**
  String get discoverNear;

  /// No description provided for @discoverElsewhere.
  ///
  /// In fr, this message translates to:
  /// **'Ailleurs au Cameroun'**
  String get discoverElsewhere;

  /// No description provided for @discoverEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Rien de prévu pour l\'instant'**
  String get discoverEmptyTitle;

  /// No description provided for @discoverEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Aucun événement public ne correspond. Créez le vôtre et rendez-le public !'**
  String get discoverEmptyBody;

  /// No description provided for @discoverLoadError.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de charger les événements.'**
  String get discoverLoadError;

  /// No description provided for @distanceKm.
  ///
  /// In fr, this message translates to:
  /// **'à {km} km'**
  String distanceKm(String km);

  /// No description provided for @distanceClose.
  ///
  /// In fr, this message translates to:
  /// **'tout près'**
  String get distanceClose;

  /// No description provided for @goingCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Soyez le premier} =1{1 participant} other{{count} participants}}'**
  String goingCount(int count);

  /// No description provided for @spotsLeft.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Complet} =1{1 place restante} other{{count} places restantes}}'**
  String spotsLeft(int count);

  /// No description provided for @seeAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout voir'**
  String get seeAll;

  /// No description provided for @homeNearEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun événement public autour de vous pour l\'instant.'**
  String get homeNearEmpty;

  /// No description provided for @homeDiscover.
  ///
  /// In fr, this message translates to:
  /// **'Explorer'**
  String get homeDiscover;

  /// No description provided for @joinCta.
  ///
  /// In fr, this message translates to:
  /// **'Je participe'**
  String get joinCta;

  /// No description provided for @joinTitle.
  ///
  /// In fr, this message translates to:
  /// **'Combien serez-vous ?'**
  String get joinTitle;

  /// No description provided for @joinConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer'**
  String get joinConfirm;

  /// No description provided for @joinedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vous participez'**
  String get joinedTitle;

  /// No description provided for @joinedPlaces.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 place réservée} other{{count} places réservées}}'**
  String joinedPlaces(int count);

  /// No description provided for @joinChange.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get joinChange;

  /// No description provided for @leaveCta.
  ///
  /// In fr, this message translates to:
  /// **'Je ne viens plus'**
  String get leaveCta;

  /// No description provided for @eventFull.
  ///
  /// In fr, this message translates to:
  /// **'Cet événement est complet.'**
  String get eventFull;

  /// No description provided for @eventAbout.
  ///
  /// In fr, this message translates to:
  /// **'Le mot des organisateurs'**
  String get eventAbout;

  /// No description provided for @decreasePlaces.
  ///
  /// In fr, this message translates to:
  /// **'Une place de moins'**
  String get decreasePlaces;

  /// No description provided for @increasePlaces.
  ///
  /// In fr, this message translates to:
  /// **'Une place de plus'**
  String get increasePlaces;

  /// No description provided for @invitationTitle.
  ///
  /// In fr, this message translates to:
  /// **'Votre invitation'**
  String get invitationTitle;

  /// No description provided for @invitationFor.
  ///
  /// In fr, this message translates to:
  /// **'Pour {name}'**
  String invitationFor(String name);

  /// No description provided for @invitationTable.
  ///
  /// In fr, this message translates to:
  /// **'Table {table}'**
  String invitationTable(String table);

  /// No description provided for @replyAttending.
  ///
  /// In fr, this message translates to:
  /// **'Je serai là'**
  String get replyAttending;

  /// No description provided for @replyDeclined.
  ///
  /// In fr, this message translates to:
  /// **'Je ne pourrai pas'**
  String get replyDeclined;

  /// No description provided for @replySaved.
  ///
  /// In fr, this message translates to:
  /// **'Réponse enregistrée.'**
  String get replySaved;

  /// No description provided for @visibilityTitle.
  ///
  /// In fr, this message translates to:
  /// **'Qui peut le voir ?'**
  String get visibilityTitle;

  /// No description provided for @visibilityPrivate.
  ///
  /// In fr, this message translates to:
  /// **'Privé'**
  String get visibilityPrivate;

  /// No description provided for @visibilityPrivateBody.
  ///
  /// In fr, this message translates to:
  /// **'Seuls vos invités reçoivent l\'invitation.'**
  String get visibilityPrivateBody;

  /// No description provided for @visibilityPublic.
  ///
  /// In fr, this message translates to:
  /// **'Public'**
  String get visibilityPublic;

  /// No description provided for @visibilityPublicBody.
  ///
  /// In fr, this message translates to:
  /// **'Proposé aux gens près de la ville choisie ; chacun peut s\'inscrire.'**
  String get visibilityPublicBody;

  /// No description provided for @eventCity.
  ///
  /// In fr, this message translates to:
  /// **'Ville'**
  String get eventCity;

  /// No description provided for @eventCityRequired.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez la ville de l\'événement.'**
  String get eventCityRequired;

  /// No description provided for @eventAtVenue.
  ///
  /// In fr, this message translates to:
  /// **'Je suis sur le lieu : utiliser ma position'**
  String get eventAtVenue;

  /// No description provided for @eventAtVenueSet.
  ///
  /// In fr, this message translates to:
  /// **'Position du lieu enregistrée'**
  String get eventAtVenueSet;

  /// No description provided for @eventAtVenueFailed.
  ///
  /// In fr, this message translates to:
  /// **'Position introuvable. La ville suffira.'**
  String get eventAtVenueFailed;

  /// No description provided for @eventCapacity.
  ///
  /// In fr, this message translates to:
  /// **'Nombre de places (facultatif)'**
  String get eventCapacity;

  /// No description provided for @eventCapacityHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. 200'**
  String get eventCapacityHint;

  /// No description provided for @eventCapacityInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Entrez un nombre entre 1 et 100 000.'**
  String get eventCapacityInvalid;

  /// No description provided for @profileEyebrow.
  ///
  /// In fr, this message translates to:
  /// **'Mon profil'**
  String get profileEyebrow;

  /// No description provided for @profileStatOrganised.
  ///
  /// In fr, this message translates to:
  /// **'Organisés'**
  String get profileStatOrganised;

  /// No description provided for @profileStatAttending.
  ///
  /// In fr, this message translates to:
  /// **'Participations'**
  String get profileStatAttending;

  /// No description provided for @profilePreferences.
  ///
  /// In fr, this message translates to:
  /// **'Préférences'**
  String get profilePreferences;

  /// No description provided for @profileShortcuts.
  ///
  /// In fr, this message translates to:
  /// **'Raccourcis'**
  String get profileShortcuts;

  /// No description provided for @profileMyEvents.
  ///
  /// In fr, this message translates to:
  /// **'Mes événements'**
  String get profileMyEvents;

  /// No description provided for @profileDiscover.
  ///
  /// In fr, this message translates to:
  /// **'Découvrir près de moi'**
  String get profileDiscover;

  /// No description provided for @profileAccount.
  ///
  /// In fr, this message translates to:
  /// **'Compte'**
  String get profileAccount;

  /// No description provided for @profileTheme.
  ///
  /// In fr, this message translates to:
  /// **'Apparence'**
  String get profileTheme;
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return L10nEn();
    case 'fr':
      return L10nFr();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
