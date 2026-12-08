import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api/api_client.dart';
import 'api/auth_api.dart';
import 'api/token_store.dart';
import 'app/app.dart';
import 'design/design.dart';
import 'features/settings/language_cubit.dart';

/// `--dart-define=GALLERY=true` opens the design-system gallery.
const showGallery = bool.fromEnvironment('GALLERY');

/// `--dart-define=SEMANTICS=true` turns on the accessibility tree at launch,
/// so browser tests can find controls by their labels on the web build.
const forceSemantics = bool.fromEnvironment('SEMANTICS');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The bundled fonts are under the SIL Open Font License; list them in the licences page.
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Inter', 'PlusJakartaSans']) {
      yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString('assets/fonts/OFL-$font.txt'));
    }
  });
  if (forceSemantics) SemanticsBinding.instance.ensureSemantics();
  if (showGallery) {
    return runApp(MaterialApp(theme: JosentTheme.light(), darkTheme: JosentTheme.dark(), home: const DesignGalleryPage()));
  }
  final prefs = await SharedPreferences.getInstance();
  final api = AuthApi(ApiClient(baseUrl: defaultApiUrl(), store: SecureSessionStore()));
  runApp(JosentApp(api: api, language: LanguageCubit(prefs)));
}
