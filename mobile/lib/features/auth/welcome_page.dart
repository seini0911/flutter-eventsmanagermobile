import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../app/brand.dart';
import '../../app/router.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import '../settings/language_cubit.dart';

/// Screen 1.1. Signing up and signing in are the same passwordless flow,
/// so both links lead to the phone number.
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final language = context.watch<LanguageCubit>().state ?? 'fr';
    return Scaffold(
      body: BrandBackdrop(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(JosentTokens.spaceXl, JosentTokens.spaceSm, JosentTokens.spaceLg, 0),
                      child: Row(
                        children: [
                          const Spacer(),
                          LanguageToggle(
                            current: language,
                            onDark: true,
                            label: t.languageSwitchLabel,
                            onChanged: context.read<LanguageCubit>().choose,
                          ),
                        ],
                      ),
                    ),
                    const RiseIn(child: Wordmark(size: 26)),
                    Expanded(child: _Showcase(t: t)),
                  ],
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: context.colors.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              ),
              padding: EdgeInsets.fromLTRB(JosentTokens.spaceXl, JosentTokens.space2xl, JosentTokens.spaceXl,
                  JosentTokens.spaceLg + MediaQuery.paddingOf(context).bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RiseIn(
                    delay: const Duration(milliseconds: 120),
                    child: Text(t.welcomeHeadline, style: context.text.headlineLarge?.copyWith(letterSpacing: -0.5)),
                  ),
                  const SizedBox(height: JosentTokens.spaceMd),
                  RiseIn(
                    delay: const Duration(milliseconds: 180),
                    child: Text(t.welcomeBody, style: context.text.bodyLarge?.copyWith(color: context.josent.inkMuted)),
                  ),
                  const SizedBox(height: JosentTokens.spaceXl),
                  RiseIn(
                    delay: const Duration(milliseconds: 240),
                    child: JosentButton(
                      label: t.welcomeStart,
                      icon: Icons.arrow_forward_rounded,
                      expand: true,
                      onPressed: () => context.go(Routes.phone),
                    ),
                  ),
                  const SizedBox(height: JosentTokens.spaceSm),
                  RiseIn(
                    delay: const Duration(milliseconds: 300),
                    child: JosentButton(
                      label: t.welcomeSignIn,
                      kind: JosentButtonKind.ghost,
                      expand: true,
                      onPressed: () => context.go(Routes.phone),
                    ),
                  ),
                  const SizedBox(height: JosentTokens.spaceXs),
                  RiseIn(
                    delay: const Duration(milliseconds: 340),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock_outline_rounded, size: 15, color: context.josent.inkMuted),
                        const SizedBox(width: 6),
                        Text(t.welcomeGuestNote, style: context.text.bodySmall?.copyWith(color: context.josent.inkMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two invitation cards floating gently, with the "RSVP" and "WhatsApp" chips.
class _Showcase extends StatefulWidget {
  const _Showcase({required this.t});

  final L10n t;

  @override
  State<_Showcase> createState() => _ShowcaseState();
}

class _ShowcaseState extends State<_Showcase> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(seconds: 5));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (JosentMotion.reduced(context)) {
      _float.stop();
    } else if (!_float.isAnimating) {
      _float.repeat();
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          final s = math.min(1.0, box.maxHeight / 330);
          return Center(
            child: SizedBox(
              width: 330 * s,
              height: 320 * s,
              child: AnimatedBuilder(
                animation: _float,
                builder: (context, _) {
                  final a = _float.value * 2 * math.pi;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: 120 * s,
                        top: (12 + 5 * math.sin(a + 1.2)) * s,
                        child: Transform.rotate(angle: 0.12, child: _BirthdayCard(scale: s)),
                      ),
                      Positioned(
                        left: 20 * s,
                        top: (40 + 6 * math.sin(a)) * s,
                        child: Transform.rotate(angle: -0.07, child: _InvitationCard(scale: s, t: t)),
                      ),
                      Positioned(
                        left: 0,
                        bottom: (16 + 4 * math.sin(a + 2.4)) * s,
                        child: _Chip(icon: Icons.check_circle_rounded, label: t.welcomeChipRsvp, dark: false, iconColor: const Color(0xFF1FB58F)),
                      ),
                      Positioned(
                        right: 0,
                        bottom: (-8 + 4 * math.sin(a + 0.6)) * s,
                        child: _Chip(icon: Icons.auto_awesome_rounded, label: t.welcomeChipWhatsapp, dark: true, iconColor: aubergine),
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _InvitationCard extends StatelessWidget {
  const _InvitationCard({required this.scale, required this.t});

  final double scale;
  final L10n t;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    const gold = Color(0xFFC98E1F);
    return Container(
      width: 190 * s,
      height: 230 * s,
      padding: EdgeInsets.all(10 * s),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18 * s),
        boxShadow: const [BoxShadow(color: Color(0x552D1B55), blurRadius: 30, offset: Offset(0, 16))],
      ),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF7F4FD),
          borderRadius: BorderRadius.vertical(top: Radius.circular(90 * s), bottom: Radius.circular(10 * s)),
          border: Border.all(color: const Color(0xFFE8B54A), width: 1.2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(t.welcomeCardInvitation, style: josentStyle(size: 9 * s, weight: FontWeight.w700, letterSpacing: 2, color: violet)),
            SizedBox(height: 10 * s),
            Text('Brenda &\nJunior',
                textAlign: TextAlign.center,
                style: josentStyle(size: 26 * s, weight: FontWeight.w600, display: true, height: 1.05, color: gold)
                    .copyWith(fontStyle: FontStyle.italic)),
            SizedBox(height: 10 * s),
            Container(width: 60 * s, height: 1, color: const Color(0xFFE8B54A)),
            SizedBox(height: 10 * s),
            Text(t.welcomeCardDate, style: josentStyle(size: 13 * s, weight: FontWeight.w700, letterSpacing: 1, color: const Color(0xFF1F1530))),
            Text('Douala', style: josentStyle(size: 11 * s, color: const Color(0xFF4A4453))),
          ],
        ),
      ),
    );
  }
}

class _BirthdayCard extends StatelessWidget {
  const _BirthdayCard({required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Container(
      width: 170 * s,
      height: 210 * s,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18 * s),
        gradient: const LinearGradient(colors: [Color(0xFF1F1530), Color(0xFF3A2470)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: const [BoxShadow(color: Color(0x552D1B55), blurRadius: 24, offset: Offset(0, 12))],
      ),
      child: Stack(
        children: [
          Positioned(
            right: 24 * s,
            top: 50 * s,
            child: Container(width: 54 * s, height: 54 * s, decoration: const BoxDecoration(color: Color(0xFF1FB58F), shape: BoxShape.circle)),
          ),
          Positioned(
            left: 12 * s,
            top: 12 * s,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 8 * s, vertical: 3 * s),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              child: Text('ANNIVERSAIRE', style: josentStyle(size: 8 * s, weight: FontWeight.w800, letterSpacing: 1, color: aubergine)),
            ),
          ),
          Positioned(
            right: 12 * s,
            top: 12 * s,
            child: Icon(Icons.celebration_rounded, color: goldAccent, size: 18 * s),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.dark, required this.iconColor});

  final IconData icon;
  final String label;
  final bool dark;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: dark ? goldAccent : Colors.white,
        borderRadius: BorderRadius.circular(JosentTokens.radiusPill),
        boxShadow: const [BoxShadow(color: Color(0x332D1B55), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 6),
          Text(label, style: josentStyle(size: 12, weight: FontWeight.w700, color: const Color(0xFF1F1530))),
        ],
      ),
    );
  }
}
