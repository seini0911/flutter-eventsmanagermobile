import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import '../events/events_page.dart';
import 'home_page.dart';
import 'profile_page.dart';

enum HomeTab { home, studio, events, venues, profile }

Widget tabPage(HomeTab tab) => switch (tab) {
      HomeTab.home => const HomePage(),
      HomeTab.profile => const ProfilePage(),
      HomeTab.studio => const ComingSoonPage(icon: Icons.palette_outlined),
      HomeTab.events => const EventsPage(),
      HomeTab.venues => const ComingSoonPage(icon: Icons.storefront_outlined),
    };

/// The signed-in app: five tabs (Accueil, Studio, Événements, Salles &
/// Prestataires, Profil). Each tab keeps its own navigation history.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final items = [
      (Icons.home_outlined, Icons.home_rounded, t.tabHome),
      (Icons.palette_outlined, Icons.palette_rounded, t.tabStudio),
      (Icons.event_outlined, Icons.event_rounded, t.tabEvents),
      (Icons.storefront_outlined, Icons.storefront_rounded, t.tabVenues),
      (Icons.person_outline_rounded, Icons.person_rounded, t.tabProfile),
    ];
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBarTheme(
        // Extends the app theme (violet pill, colours): only the labels are smaller, to fit five tabs.
        data: Theme.of(context).navigationBarTheme.copyWith(
          labelTextStyle: WidgetStateProperty.resolveWith(
            (s) => josentStyle(size: 11, weight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500, color: context.colors.onSurface),
          ),
        ),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          animationDuration: JosentMotion.slow(context),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: [
            for (final (icon, selected, label) in items)
              NavigationDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: label, tooltip: ''),
          ],
        ),
      ),
    );
  }
}

/// A tab whose module is not built yet. Says so plainly.
class ComingSoonPage extends StatelessWidget {
  const ComingSoonPage({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: RiseIn(child: EmptyState(icon: icon, title: t.comingSoonTitle, message: t.comingSoonBody)),
        ),
      ),
    );
  }
}
