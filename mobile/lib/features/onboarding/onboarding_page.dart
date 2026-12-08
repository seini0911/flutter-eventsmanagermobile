import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../api/auth_api.dart';
import '../../api/models.dart';
import '../../app/brand.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_bloc.dart';
import '../settings/language_cubit.dart';
import 'onboarding_cubit.dart';

const cities = ['Douala', 'Yaoundé', 'Bafoussam', 'Kribi'];

/// Screen 1.4: name, city and what the user is here for. Everything is
/// optional; "Passer" saves nothing but the language.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (c) => OnboardingCubit(c.read<AuthApi>()), child: const _OnboardingView());
  }
}

class _OnboardingView extends StatefulWidget {
  const _OnboardingView();

  @override
  State<_OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<_OnboardingView> {
  final _otherCity = TextEditingController();
  bool _other = false;

  @override
  void dispose() {
    _otherCity.dispose();
    super.dispose();
  }

  Future<void> _done(Future<dynamic> Function(OnboardingCubit, String) action) async {
    final auth = context.read<AuthBloc>();
    final user = await action(context.read<OnboardingCubit>(), context.read<LanguageCubit>().state ?? 'fr');
    if (user != null) auth.add(AuthUserChanged(user)); // onboarded: the router opens the app
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    return BlocBuilder<OnboardingCubit, OnboardingState>(
      builder: (context, s) {
        final cubit = context.read<OnboardingCubit>();
        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceLg),
                  child: StepHeader(
                    step: 3,
                    stepLabel: t.stepOf(3, 3),
                    backLabel: t.back,
                    trailing: TextButton(
                      onPressed: s.saving ? null : () => _done((c, l) => c.skip(language: l)),
                      child: Text(t.profileSkip),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(JosentTokens.spaceXl),
                    children: [
                      RiseIn(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: context.josent.successFixed, borderRadius: BorderRadius.circular(JosentTokens.radiusPill)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Icons.verified_rounded, size: 16, color: context.josent.success),
                              const SizedBox(width: 6),
                              Text(t.profileVerified, style: context.text.labelMedium?.copyWith(color: context.josent.success)),
                            ]),
                          ),
                        ),
                      ),
                      const SizedBox(height: JosentTokens.spaceLg),
                      RiseIn(delay: const Duration(milliseconds: 60), child: Text(t.profileStepTitle, style: context.text.headlineLarge)),
                      const SizedBox(height: JosentTokens.spaceSm),
                      RiseIn(
                        delay: const Duration(milliseconds: 100),
                        child: Text(t.profileStepBody, style: context.text.bodyLarge?.copyWith(color: context.josent.inkMuted)),
                      ),
                      const SizedBox(height: JosentTokens.spaceXl),
                      RiseIn(
                        delay: const Duration(milliseconds: 140),
                        child: Row(
                          children: [
                            ExcludeSemantics(child: _Avatar(name: s.name)), // decorative: mirrors the name field
                            const SizedBox(width: JosentTokens.spaceLg),
                            Expanded(
                              child: JosentTextField(
                                label: t.profileName,
                                hint: t.profileNameHint,
                                autofillHints: const [AutofillHints.name],
                                onChanged: cubit.nameChanged,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: JosentTokens.spaceXl),
                      RiseIn(delay: const Duration(milliseconds: 180), child: Text(t.profileCity, style: context.text.titleSmall)),
                      const SizedBox(height: JosentTokens.spaceSm),
                      RiseIn(
                        delay: const Duration(milliseconds: 210),
                        child: Wrap(
                          spacing: JosentTokens.spaceSm,
                          runSpacing: JosentTokens.spaceSm,
                          children: [
                            for (final city in cities)
                              ChoiceChip(
                                label: Text(city),
                                selected: !_other && s.city == city,
                                onSelected: (on) {
                                  setState(() => _other = false);
                                  cubit.cityChanged(on ? city : '');
                                },
                              ),
                            ChoiceChip(
                              label: const Icon(Icons.more_horiz_rounded, size: 18),
                              tooltip: '…',
                              selected: _other,
                              onSelected: (on) {
                                setState(() => _other = on);
                                cubit.cityChanged(on ? _otherCity.text : '');
                              },
                            ),
                          ],
                        ),
                      ),
                      SmoothSize(child: _other
                            ? Padding(
                                padding: const EdgeInsets.only(top: JosentTokens.spaceMd),
                                child: JosentTextField(label: t.profileCity, controller: _otherCity, onChanged: cubit.cityChanged),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                      const SizedBox(height: JosentTokens.spaceXl),
                      RiseIn(
                        delay: const Duration(milliseconds: 240),
                        child: Text(t.profileIntentsLabel,
                            style: josentStyle(size: 11, weight: FontWeight.w600, letterSpacing: 1.3, color: context.colors.primary)),
                      ),
                      const SizedBox(height: JosentTokens.spaceMd),
                      for (final (i, (intent, icon, label)) in [
                        (UserIntent.organise, Icons.celebration_rounded, t.intentOrganise),
                        (UserIntent.rentHall, Icons.apartment_rounded, t.intentRentHall),
                        (UserIntent.provideServices, Icons.storefront_rounded, t.intentProvideServices),
                        (UserIntent.institution, Icons.account_balance_rounded, t.intentInstitution),
                      ].indexed) ...[
                        RiseIn(
                          delay: Duration(milliseconds: 270 + 50 * i),
                          child: _IntentTile(
                            icon: icon,
                            label: label,
                            selected: s.intents.contains(intent),
                            onTap: () => cubit.toggleIntent(intent),
                          ),
                        ),
                        const SizedBox(height: JosentTokens.spaceSm),
                      ],
                    ],
                  ),
                ),
                SmoothSize(child: s.failed
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceXl),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(s.networkError ? t.errorNetwork : t.errorGeneric,
                                style: context.text.bodyMedium?.copyWith(color: context.josent.danger)),
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(JosentTokens.spaceXl, JosentTokens.spaceSm, JosentTokens.spaceXl, JosentTokens.spaceLg),
                  child: JosentButton(
                    label: t.profileSubmit,
                    icon: Icons.arrow_forward_rounded,
                    expand: true,
                    loading: s.saving,
                    onPressed: () => _done((c, l) => c.submit(language: l)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Initials that follow the name being typed.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final initials = initialsOf(name);
    return Container(
      width: 72,
      height: 72,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [violet, aubergine], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: AnimatedSwitcher(
        duration: JosentMotion.base(context),
        transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
        child: initials.isEmpty
            ? const Icon(Icons.person_rounded, key: ValueKey(''), color: Colors.white, size: 34)
            : Text(initials, key: ValueKey(initials), style: josentStyle(size: 24, weight: FontWeight.w800, display: true, color: Colors.white)),
      ),
    );
  }
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '';
  final first = parts.first.characters.first;
  final last = parts.length > 1 ? parts.last.characters.first : '';
  return (first + last).toUpperCase();
}

class _IntentTile extends StatelessWidget {
  const _IntentTile({required this.icon, required this.label, required this.selected, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      checked: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      child: PressableScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: JosentMotion.base(context),
          curve: JosentTokens.ease,
          padding: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceLg, vertical: JosentTokens.spaceMd),
          decoration: BoxDecoration(
            color: selected ? c.primaryFixed.withValues(alpha: c.brightness == Brightness.light ? 0.55 : 0.25) : c.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(JosentTokens.radiusLg),
            border: Border.all(color: selected ? c.primary : c.outlineVariant.withValues(alpha: 0.6), width: selected ? 1.6 : 1),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: JosentMotion.base(context),
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: selected ? c.primary : c.surfaceContainerHigh, borderRadius: BorderRadius.circular(JosentTokens.radiusMd)),
                child: Icon(icon, size: 20, color: selected ? c.onPrimary : c.primary),
              ),
              const SizedBox(width: JosentTokens.spaceMd),
              Expanded(child: Text(label, style: context.text.titleSmall)),
              AnimatedScale(
                scale: selected ? 1 : 0,
                duration: JosentMotion.base(context),
                curve: Curves.easeOutBack,
                child: Icon(Icons.check_circle_rounded, color: c.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
