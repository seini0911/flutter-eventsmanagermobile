import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:josent/core/common/bottomNavigationBar/bloc/navigation_bloc.dart';
import 'package:josent/core/common/presentation/pages/welcome/welcome_page.dart';
import 'package:josent/design/design.dart';

/// `flutter run --dart-define=GALLERY=true` opens the design-system gallery.
const showGallery = bool.fromEnvironment('GALLERY');

void main() {
  // The bundled fonts are under the SIL Open Font License; list them in the licences page.
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Inter', 'PlusJakartaSans']) {
      yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString('assets/fonts/OFL-$font.txt'));
    }
  });
  runApp(const JosentApp());
}

class JosentApp extends StatelessWidget {
  const JosentApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [BlocProvider(create: (_) => NavigationBloc())],
      child: MaterialApp(
        title: 'JOSENT',
        debugShowCheckedModeBanner: false,
        theme: JosentTheme.light(),
        darkTheme: JosentTheme.dark(),
        themeMode: ThemeMode.system,
        home: showGallery ? const DesignGalleryPage() : const WelcomePage(),
      ),
    );
  }
}
