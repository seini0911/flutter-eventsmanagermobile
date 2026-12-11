// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class L10nFr extends L10n {
  L10nFr([String locale = 'fr']) : super(locale);

  @override
  String get languageTitle => 'Bienvenue';

  @override
  String get languageSubtitle => 'Choisissez votre langue';

  @override
  String get languageFrench => 'Français';

  @override
  String get languageFrenchHint => 'Continuer en français';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageEnglishHint => 'Continue in English';

  @override
  String get languageNote => 'Modifiable à tout moment dans Profil';

  @override
  String get continueAction => 'Continuer';

  @override
  String get languageSwitchLabel => 'Changer de langue';

  @override
  String get welcomeHeadline => 'Créez, invitez, célébrez.';

  @override
  String get welcomeBody =>
      'Faire-part, flyers, salles, prestataires et invités : tout votre événement au même endroit, payé par MTN MoMo ou Orange Money.';

  @override
  String get welcomeStart => 'Commencer';

  @override
  String get welcomeSignIn => 'J\'ai déjà un compte · Se connecter';

  @override
  String get welcomeGuestNote => 'Aucun compte nécessaire pour les invités';

  @override
  String get welcomeCardInvitation => 'INVITATION';

  @override
  String get welcomeCardDate => '14 · 02 · 2027';

  @override
  String get welcomeChipRsvp => 'RSVP confirmé';

  @override
  String get welcomeChipWhatsapp => 'Prêt pour WhatsApp Status';

  @override
  String stepOf(int step, int total) {
    return 'Étape $step sur $total';
  }

  @override
  String get back => 'Retour';

  @override
  String get phoneTitle => 'Quel est votre numéro ?';

  @override
  String get phoneBody =>
      'Nous vous envoyons un code à 6 chiffres. Pas de mot de passe à retenir.';

  @override
  String get phoneLabel => 'Numéro de téléphone';

  @override
  String get phoneHint => '6 XX XX XX XX';

  @override
  String operatorDetected(String operator) {
    return '$operator détecté';
  }

  @override
  String get channelLabel => 'Recevoir le code par';

  @override
  String get channelSms => 'SMS';

  @override
  String get channelWhatsapp => 'WhatsApp';

  @override
  String get phonePrivacy =>
      'Votre numéro sert d\'identifiant et pour vos paiements MoMo / Orange Money. Il n\'est jamais partagé.';

  @override
  String get phoneSubmit => 'Recevoir le code';

  @override
  String get phoneTerms =>
      'En continuant, vous acceptez les Conditions d\'utilisation et la Politique de confidentialité.';

  @override
  String get codeTitle => 'Entrez le code';

  @override
  String codeSentBy(String channel, String phone) {
    return 'Envoyé par $channel au $phone';
  }

  @override
  String get codeEdit => 'Modifier';

  @override
  String get codeLabel => 'Code à 6 chiffres';

  @override
  String codeResendIn(String time) {
    return 'Renvoyer le code dans $time';
  }

  @override
  String get codeResend => 'Renvoyer le code';

  @override
  String get codeResent => 'Nouveau code envoyé';

  @override
  String get codeByWhatsapp => 'Recevoir par WhatsApp';

  @override
  String get codeBySms => 'Recevoir par SMS';

  @override
  String get codeLockNote =>
      'Après 5 essais incorrects, la connexion est bloquée 15 min.';

  @override
  String get codeVerify => 'Vérifier';

  @override
  String get keypadDelete => 'Effacer';

  @override
  String get profileStepTitle => 'Faisons connaissance';

  @override
  String get profileStepBody =>
      'Ces informations personnalisent votre accueil.';

  @override
  String get profileVerified => 'Numéro vérifié';

  @override
  String get profileSkip => 'Passer';

  @override
  String get profileName => 'Nom complet';

  @override
  String get profileNameHint => 'Ex. Brenda Ateba';

  @override
  String get profileCity => 'Ville';

  @override
  String get profileIntentsLabel => 'JE SUIS ICI POUR…';

  @override
  String get intentOrganise => 'Organiser un événement';

  @override
  String get intentRentHall => 'Louer ma salle';

  @override
  String get intentProvideServices => 'Proposer mes services';

  @override
  String get intentInstitution => 'Une institution';

  @override
  String get profileSubmit => 'C\'est parti';

  @override
  String greetingMorning(String name) {
    return 'Bonjour $name';
  }

  @override
  String greetingEvening(String name) {
    return 'Bonsoir $name';
  }

  @override
  String get homeNoEventTitle => 'Votre premier événement';

  @override
  String get homeNoEventBody =>
      'Mariage, anniversaire, dot, obsèques… Créez-le, invitez vos proches et suivez les réponses ici.';

  @override
  String get homeCreateEvent => 'Créer un événement';

  @override
  String get quickActions => 'Actions rapides';

  @override
  String get quickDesign => 'Créer un design';

  @override
  String get quickNewEvent => 'Nouvel événement';

  @override
  String get quickFindHall => 'Trouver une salle';

  @override
  String get quickProviders => 'Prestataires';

  @override
  String get todoTitle => 'À faire';

  @override
  String get todoEmpty =>
      'Rien à faire pour l\'instant. Vos tâches apparaîtront ici.';

  @override
  String get tabHome => 'Accueil';

  @override
  String get tabStudio => 'Studio';

  @override
  String get tabEvents => 'Événements';

  @override
  String get tabVenues => 'Salles';

  @override
  String get tabProfile => 'Profil';

  @override
  String get comingSoonTitle => 'Bientôt disponible';

  @override
  String get comingSoonBody =>
      'Cette partie de JOSENT arrive dans une prochaine version.';

  @override
  String get profileLanguage => 'Langue';

  @override
  String get profileSignOut => 'Se déconnecter';

  @override
  String get profilePhone => 'Téléphone';

  @override
  String get profileNoName => 'Sans nom';

  @override
  String get errorNetwork =>
      'Connexion impossible. Vérifiez votre réseau et réessayez.';

  @override
  String get errorInvalidPhone =>
      'Entrez un numéro camerounais valide, ex. 6 77 45 12 89.';

  @override
  String get errorInvalidCode => 'Code incorrect ou expiré.';

  @override
  String errorRateLimited(String time) {
    return 'Trop d\'essais. Réessayez dans $time.';
  }

  @override
  String get errorGeneric => 'Une erreur est survenue. Réessayez.';

  @override
  String get eventsTitle => 'Mes événements';

  @override
  String get eventsEmptyTitle => 'Aucun événement pour l\'instant';

  @override
  String get eventsEmptyBody =>
      'Créez votre premier événement : programme, invités et réponses au même endroit.';

  @override
  String get eventsNew => 'Nouvel événement';

  @override
  String get eventsLoadError => 'Impossible de charger vos événements.';

  @override
  String get retry => 'Réessayer';

  @override
  String eventType(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'wedding': 'Mariage',
      'dot': 'Dot',
      'birthday': 'Anniversaire',
      'baptism': 'Baptême',
      'funeral': 'Obsèques',
      'corporate': 'Entreprise',
      'other': 'Autre',
    });
    return '$_temp0';
  }

  @override
  String eventGuestCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count invités',
      one: '1 invité',
      zero: 'Aucun invité',
    );
    return '$_temp0';
  }

  @override
  String eventAttendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count confirmés',
      one: '1 confirmé',
      zero: 'aucune confirmation',
    );
    return '$_temp0';
  }

  @override
  String get eventCancelled => 'Annulé';

  @override
  String get newEventType => 'Type d\'événement';

  @override
  String get newEventName => 'Titre';

  @override
  String get newEventNameHint => 'Ex. Brenda & Junior';

  @override
  String get newEventMessage => 'Un mot pour vos invités (facultatif)';

  @override
  String get newEventMessageHint =>
      'Ex. Nous serions heureux de vous compter parmi nous.';

  @override
  String get newEventProgramme => 'Programme';

  @override
  String get newEventProgrammeHint =>
      'Chaque moment a son lieu et son heure : dot, mairie, église, réception…';

  @override
  String get newEventPartName => 'Moment';

  @override
  String get newEventPartNameHint => 'Ex. Mariage civil';

  @override
  String get newEventPartPlace => 'Lieu';

  @override
  String get newEventPartPlaceHint => 'Ex. Mairie de Douala Ier';

  @override
  String get newEventPartWhen => 'Date et heure';

  @override
  String get newEventPickWhen => 'Choisir';

  @override
  String get newEventAddPart => 'Ajouter un moment';

  @override
  String get newEventRemovePart => 'Retirer ce moment';

  @override
  String get newEventCreate => 'Créer l\'événement';

  @override
  String get newEventTitleRequired => 'Donnez un titre à votre événement.';

  @override
  String get newEventPartRequired =>
      'Chaque moment a besoin d\'un nom, d\'une date et d\'une heure.';

  @override
  String get eventProgramme => 'Programme';

  @override
  String get eventGuests => 'Invités';

  @override
  String get eventAddGuest => 'Ajouter un invité';

  @override
  String get eventGuestsEmpty =>
      'Ajoutez vos invités : chacun reçoit son propre lien d\'invitation.';

  @override
  String get statReplies => 'Réponses';

  @override
  String get statAttending => 'Confirmés';

  @override
  String get statPending => 'En attente';

  @override
  String get statDeclined => 'Déclinés';

  @override
  String get rsvpPending => 'En attente';

  @override
  String get rsvpAttending => 'Confirmé';

  @override
  String get rsvpDeclined => 'Décliné';

  @override
  String placesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places',
      one: '1 place',
    );
    return '$_temp0';
  }

  @override
  String get guestName => 'Nom de l\'invité';

  @override
  String get guestNameHint => 'Ex. Tante Marie';

  @override
  String get guestPhone => 'Téléphone (facultatif)';

  @override
  String get guestPlaces => 'Places';

  @override
  String get guestAdd => 'Ajouter';

  @override
  String get guestNameRequired => 'Entrez le nom de l\'invité.';

  @override
  String get guestExists => 'Ce numéro est déjà invité.';

  @override
  String guestAdded(String name) {
    return '$name est invité(e).';
  }

  @override
  String get copyInvitation => 'Copier le lien d\'invitation';

  @override
  String get invitationCopied =>
      'Lien copié. Collez-le dans WhatsApp ou un SMS.';

  @override
  String get removeGuest => 'Retirer l\'invité';

  @override
  String guestNote(String note) {
    return 'Note : $note';
  }

  @override
  String get cancelEvent => 'Annuler l\'événement';

  @override
  String get cancelEventBody =>
      'Vos invités verront que l\'événement est annulé et ne pourront plus répondre.';

  @override
  String get keepEvent => 'Garder';

  @override
  String get eventCancelledBanner => 'Cet événement est annulé.';

  @override
  String get tabVenuesFull => 'Salles et prestataires';

  @override
  String get eventsEyebrow => 'Votre espace';

  @override
  String get eventsSubtitle => 'Organisez, invitez, suivez les réponses.';

  @override
  String get eventsStatUpcoming => 'À venir';

  @override
  String get eventsStatGuests => 'Invités';

  @override
  String get eventsStatConfirmed => 'Confirmés';

  @override
  String get eventsTabOrganising => 'J\'organise';

  @override
  String get eventsTabAttending => 'J\'y participe';

  @override
  String get attendingEmptyTitle => 'Aucune participation pour l\'instant';

  @override
  String get attendingEmptyBody =>
      'Les événements publics que vous rejoignez et les invitations envoyées à votre numéro apparaissent ici.';

  @override
  String byHost(String name) {
    return 'Par $name';
  }

  @override
  String get badgePublic => 'Public';

  @override
  String get badgePrivate => 'Privé';

  @override
  String get badgeInvitation => 'Invitation';

  @override
  String get discoverEyebrow => 'Découvrir';

  @override
  String get discoverTitle => 'Événements près de vous';

  @override
  String get discoverFromDevice => 'Autour de votre position';

  @override
  String discoverFromCity(String city) {
    return 'Autour de $city';
  }

  @override
  String get discoverEverywhere => 'Partout au Cameroun';

  @override
  String get discoverSearchHint => 'Rechercher un événement, une ville…';

  @override
  String get discoverUseLocation => 'Utiliser ma position';

  @override
  String get discoverLocationOff =>
      'Activez la localisation pour voir ce qui se passe autour de vous.';

  @override
  String get discoverLocationDenied =>
      'Autorisez la localisation dans les réglages pour voir ce qui se passe autour de vous.';

  @override
  String get discoverOpenSettings => 'Réglages';

  @override
  String get discoverAllTypes => 'Tout';

  @override
  String get discoverNear => 'Près de vous';

  @override
  String get discoverElsewhere => 'Ailleurs au Cameroun';

  @override
  String get discoverEmptyTitle => 'Rien de prévu pour l\'instant';

  @override
  String get discoverEmptyBody =>
      'Aucun événement public ne correspond. Créez le vôtre et rendez-le public !';

  @override
  String get discoverLoadError => 'Impossible de charger les événements.';

  @override
  String distanceKm(String km) {
    return 'à $km km';
  }

  @override
  String get distanceClose => 'tout près';

  @override
  String goingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count participants',
      one: '1 participant',
      zero: 'Soyez le premier',
    );
    return '$_temp0';
  }

  @override
  String spotsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places restantes',
      one: '1 place restante',
      zero: 'Complet',
    );
    return '$_temp0';
  }

  @override
  String get seeAll => 'Tout voir';

  @override
  String get homeNearEmpty =>
      'Aucun événement public autour de vous pour l\'instant.';

  @override
  String get homeDiscover => 'Explorer';

  @override
  String get joinCta => 'Je participe';

  @override
  String get joinTitle => 'Combien serez-vous ?';

  @override
  String get joinConfirm => 'Confirmer';

  @override
  String get joinedTitle => 'Vous participez';

  @override
  String joinedPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places réservées',
      one: '1 place réservée',
    );
    return '$_temp0';
  }

  @override
  String get joinChange => 'Modifier';

  @override
  String get leaveCta => 'Je ne viens plus';

  @override
  String get eventFull => 'Cet événement est complet.';

  @override
  String get eventAbout => 'Le mot des organisateurs';

  @override
  String get decreasePlaces => 'Une place de moins';

  @override
  String get increasePlaces => 'Une place de plus';

  @override
  String get invitationTitle => 'Votre invitation';

  @override
  String invitationFor(String name) {
    return 'Pour $name';
  }

  @override
  String invitationTable(String table) {
    return 'Table $table';
  }

  @override
  String get replyAttending => 'Je serai là';

  @override
  String get replyDeclined => 'Je ne pourrai pas';

  @override
  String get replySaved => 'Réponse enregistrée.';

  @override
  String get visibilityTitle => 'Qui peut le voir ?';

  @override
  String get visibilityPrivate => 'Privé';

  @override
  String get visibilityPrivateBody =>
      'Seuls vos invités reçoivent l\'invitation.';

  @override
  String get visibilityPublic => 'Public';

  @override
  String get visibilityPublicBody =>
      'Proposé aux gens près de la ville choisie ; chacun peut s\'inscrire.';

  @override
  String get eventCity => 'Ville';

  @override
  String get eventCityRequired => 'Choisissez la ville de l\'événement.';

  @override
  String get eventAtVenue => 'Je suis sur le lieu : utiliser ma position';

  @override
  String get eventAtVenueSet => 'Position du lieu enregistrée';

  @override
  String get eventAtVenueFailed => 'Position introuvable. La ville suffira.';

  @override
  String get eventCapacity => 'Nombre de places (facultatif)';

  @override
  String get eventCapacityHint => 'Ex. 200';

  @override
  String get eventCapacityInvalid => 'Entrez un nombre entre 1 et 100 000.';

  @override
  String get profileEyebrow => 'Mon profil';

  @override
  String get profileStatOrganised => 'Organisés';

  @override
  String get profileStatAttending => 'Participations';

  @override
  String get profilePreferences => 'Préférences';

  @override
  String get profileShortcuts => 'Raccourcis';

  @override
  String get profileMyEvents => 'Mes événements';

  @override
  String get profileDiscover => 'Découvrir près de moi';

  @override
  String get profileAccount => 'Compte';

  @override
  String get profileTheme => 'Apparence';
}
