import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/brand.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_bloc.dart';
import '../auth/phone.dart';
import '../onboarding/onboarding_page.dart' show initialsOf;
import '../settings/language_cubit.dart';

/// Profile tab: who is signed in, the app's language, and signing out.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final user = context.select((AuthBloc b) => b.state.user);
    final language = context.watch<LanguageCubit>().state ?? 'fr';
    if (user == null) return const SizedBox.shrink();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(JosentTokens.spaceXl),
          children: [
            RiseIn(
              child: Column(
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [violet, aubergine], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    ),
                    child: initialsOf(user.name).isEmpty
                        ? const Icon(Icons.person_rounded, color: Colors.white, size: 40)
                        : Text(initialsOf(user.name), style: josentStyle(size: 30, weight: FontWeight.w800, display: true, color: Colors.white)),
                  ),
                  const SizedBox(height: JosentTokens.spaceMd),
                  Text(user.name.isEmpty ? t.profileNoName : user.name, style: context.text.headlineSmall),
                  if (user.city.isNotEmpty) Text(user.city, style: context.text.bodyMedium?.copyWith(color: context.josent.inkMuted)),
                ],
              ),
            ),
            const SizedBox(height: JosentTokens.space2xl),
            RiseIn(
              delay: const Duration(milliseconds: 80),
              child: JosentCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.phone_iphone_rounded),
                      title: Text(t.profilePhone),
                      subtitle: Text(CmPhone.display(user.phone)),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.translate_rounded),
                      title: Text(t.profileLanguage),
                      trailing: SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 'fr', label: Text('FR'), tooltip: 'Français'),
                          ButtonSegment(value: 'en', label: Text('EN'), tooltip: 'English'),
                        ],
                        selected: {language},
                        onSelectionChanged: (s) => context.read<LanguageCubit>().choose(s.first),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: JosentTokens.spaceXl),
            RiseIn(
              delay: const Duration(milliseconds: 140),
              child: JosentButton(
                label: t.profileSignOut,
                icon: Icons.logout_rounded,
                kind: JosentButtonKind.secondary,
                expand: true,
                onPressed: () => context.read<AuthBloc>().add(const AuthSignOutRequested()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
