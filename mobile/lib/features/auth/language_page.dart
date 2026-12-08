import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app/brand.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import '../settings/language_cubit.dart';

/// Screen 1.0, first launch only: choose French or English. The page
/// previews the choice (its own texts switch language) before confirming.
class LanguagePage extends StatefulWidget {
  const LanguagePage({super.key});

  @override
  State<LanguagePage> createState() => _LanguagePageState();
}

class _LanguagePageState extends State<LanguagePage> {
  String? _selected;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _selected ??= LanguageCubit.suggested(View.of(context).platformDispatcher.locale);
  }

  @override
  Widget build(BuildContext context) {
    final t = lookupL10n(Locale(_selected!));
    final fast = JosentMotion.base(context);
    return Scaffold(
      body: BrandBackdrop(
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceXl),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const RiseIn(child: Wordmark(size: 34)),
                      const SizedBox(height: JosentTokens.space2xl),
                      RiseIn(
                        delay: const Duration(milliseconds: 80),
                        child: AnimatedSwitcher(
                          duration: fast,
                          transitionBuilder: (child, a) => FadeTransition(
                            opacity: a,
                            child: SlideTransition(position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(a), child: child),
                          ),
                          child: Text(
                            t.languageTitle,
                            key: ValueKey(_selected),
                            textAlign: TextAlign.center,
                            style: josentStyle(size: 40, weight: FontWeight.w800, display: true, letterSpacing: -0.8, color: Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(height: JosentTokens.spaceSm),
                      // Both languages: the user has not chosen yet.
                      RiseIn(
                        delay: const Duration(milliseconds: 140),
                        child: Text(
                          '${lookupL10n(const Locale('fr')).languageSubtitle} · ${lookupL10n(const Locale('en')).languageSubtitle}',
                          textAlign: TextAlign.center,
                          style: josentStyle(size: 15, color: Colors.white.withValues(alpha: 0.8), height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _Sheet(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, code) in [(0, 'fr'), (1, 'en')]) ...[
                      RiseIn(
                        delay: Duration(milliseconds: 200 + 70 * i),
                        child: _LanguageOption(
                          code: code,
                          title: code == 'fr' ? t.languageFrench : t.languageEnglish,
                          hint: code == 'fr' ? t.languageFrenchHint : t.languageEnglishHint,
                          selected: _selected == code,
                          onTap: () => setState(() => _selected = code),
                        ),
                      ),
                      const SizedBox(height: JosentTokens.spaceMd),
                    ],
                    RiseIn(
                      delay: const Duration(milliseconds: 340),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.tune_rounded, size: 16, color: context.josent.inkMuted),
                          const SizedBox(width: 6),
                          Flexible(
                            child: AnimatedSwitcher(
                              duration: fast,
                              child: Text(t.languageNote,
                                  key: ValueKey(_selected), style: context.text.bodySmall?.copyWith(color: context.josent.inkMuted)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: JosentTokens.spaceLg),
                    RiseIn(
                      delay: const Duration(milliseconds: 400),
                      child: JosentButton(
                        label: t.continueAction,
                        icon: Icons.arrow_forward_rounded,
                        expand: true,
                        onPressed: () => context.read<LanguageCubit>().choose(_selected!),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The white sheet rising over the violet backdrop.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: const [BoxShadow(color: Color(0x332D1B55), blurRadius: 32, offset: Offset(0, -8))],
      ),
      padding: EdgeInsets.fromLTRB(JosentTokens.spaceXl, JosentTokens.space2xl, JosentTokens.spaceXl,
          JosentTokens.spaceXl + MediaQuery.paddingOf(context).bottom),
      child: child,
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({required this.code, required this.title, required this.hint, required this.selected, required this.onTap});

  final String code;
  final String title;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = JosentMotion.base(context);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: title,
      hint: hint,
      excludeSemantics: true,
      child: PressableScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: d,
          curve: JosentTokens.ease,
          padding: const EdgeInsets.all(JosentTokens.spaceLg),
          decoration: BoxDecoration(
            color: selected ? c.primaryFixed.withValues(alpha: c.brightness == Brightness.light ? 0.55 : 0.25) : c.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(JosentTokens.radiusCard),
            border: Border.all(color: selected ? c.primary : c.outlineVariant.withValues(alpha: 0.5), width: selected ? 2 : 1),
            boxShadow: selected ? const [BoxShadow(color: Color(0x1F2D1B55), blurRadius: 24, offset: Offset(0, 10))] : const [],
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: d,
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? c.primary : c.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(JosentTokens.radiusLg),
                ),
                child: Text(code.toUpperCase(),
                    style: josentStyle(size: 16, weight: FontWeight.w800, display: true, color: selected ? c.onPrimary : c.onSurface)),
              ),
              const SizedBox(width: JosentTokens.spaceLg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(hint, style: context.text.bodySmall?.copyWith(color: context.josent.inkMuted)),
                  ],
                ),
              ),
              AnimatedSwitcher(
                duration: d,
                transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                child: selected
                    ? Icon(Icons.check_circle_rounded, key: const ValueKey(true), color: c.primary, size: 26)
                    : Icon(Icons.radio_button_unchecked_rounded, key: const ValueKey(false), color: c.outlineVariant, size: 26),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
