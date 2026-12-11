import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/aurora.dart';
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
    final NavItem venues = (icon: Icons.storefront_outlined, selectedIcon: Icons.storefront_rounded, label: t.tabVenues, semanticLabel: t.tabVenuesFull);
    final items = <NavItem>[
      (icon: Icons.home_outlined, selectedIcon: Icons.home_rounded, label: t.tabHome, semanticLabel: null),
      (icon: Icons.palette_outlined, selectedIcon: Icons.palette_rounded, label: t.tabStudio, semanticLabel: null),
      (icon: Icons.event_outlined, selectedIcon: Icons.event_rounded, label: t.tabEvents, semanticLabel: null),
      venues,
      (icon: Icons.person_outline_rounded, selectedIcon: Icons.person_rounded, label: t.tabProfile, semanticLabel: null),
    ];
    return Scaffold(
      body: shell,
      bottomNavigationBar: JosentNavBar(
        items: items,
        selected: shell.currentIndex,
        onSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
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
