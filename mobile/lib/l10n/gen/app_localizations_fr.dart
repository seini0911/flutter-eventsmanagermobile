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
  String get tabVenues => 'Salles & Prestataires';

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
}
