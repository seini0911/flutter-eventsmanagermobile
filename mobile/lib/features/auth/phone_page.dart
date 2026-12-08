import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../api/models.dart';
import '../../app/brand.dart';
import '../../app/router.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import '../settings/language_cubit.dart';
import 'error_text.dart';
import 'phone.dart';
import 'sign_in_cubit.dart';

/// Screen 1.2: the phone number and how to receive the code.
class PhonePage extends StatefulWidget {
  const PhonePage({super.key});

  @override
  State<PhonePage> createState() => _PhonePageState();
}

class _PhonePageState extends State<PhonePage> {
  late final TextEditingController _phone = TextEditingController(text: CmPhone.format(context.read<SignInCubit>().state.digits));
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Keeps a "try again in 00:42" countdown live, and clears it when the wait is over.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && context.read<SignInCubit>().state.error == SignInError.rateLimited) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final cubit = context.read<SignInCubit>();
    final language = context.read<LanguageCubit>().state ?? 'fr';
    if (await cubit.requestCode(language: language) && mounted) context.go(Routes.code);
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final language = context.watch<LanguageCubit>().state ?? 'fr';
    return BlocBuilder<SignInCubit, SignInState>(
      builder: (context, s) {
        final operator = CmPhone.operator(s.digits);
        final now = DateTime.now();
        final error = visibleError(s, now);
        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceLg),
                  child: StepHeader(
                    step: 1,
                    stepLabel: t.stepOf(1, 3),
                    backLabel: t.back,
                    onBack: () => context.go(Routes.welcome),
                    trailing: LanguageToggle(
                      current: language,
                      label: t.languageSwitchLabel,
                      onChanged: context.read<LanguageCubit>().choose,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      JosentTokens.spaceXl,
                      JosentTokens.spaceXl,
                      JosentTokens.spaceXl,
                      JosentTokens.spaceXl,
                    ),
                    children: [
                      const RiseIn(child: _IconTile(icon: Icons.sim_card_rounded)),
                      const SizedBox(height: JosentTokens.spaceXl),
                      RiseIn(
                        delay: const Duration(milliseconds: 60),
                        child: Text(t.phoneTitle, style: context.text.headlineLarge),
                      ),
                      const SizedBox(height: JosentTokens.spaceSm),
                      RiseIn(
                        delay: const Duration(milliseconds: 110),
                        child: Text(t.phoneBody, style: context.text.bodyLarge?.copyWith(color: context.josent.inkMuted)),
                      ),
                      const SizedBox(height: JosentTokens.spaceXl),
                      RiseIn(
                        delay: const Duration(milliseconds: 160),
                        child: _PhoneField(
                          controller: _phone,
                          label: t.phoneLabel,
                          hint: t.phoneHint,
                          error: error != null,
                          onChanged: (v) {
                            context.read<SignInCubit>().phoneChanged(v);
                            final formatted = CmPhone.format(CmPhone.digits(v));
                            if (formatted != v) {
                              _phone.value = TextEditingValue(
                                text: formatted,
                                selection: TextSelection.collapsed(offset: formatted.length),
                              );
                            }
                          },
                          onSubmitted: s.phoneValid ? (_) => _submit() : null,
                        ),
                      ),
                      // Operator hint, or the error: they appear and disappear smoothly.
                      SmoothSize(
                        alignment: Alignment.topLeft,
                        child: AnimatedSwitcher(
                          duration: JosentMotion.base(context),
                          child: error != null
                              ? Padding(
                                  key: ValueKey('e${s.attempt}'),
                                  padding: const EdgeInsets.only(top: JosentTokens.spaceMd),
                                  child: _ErrorLine(signInErrorText(t, error, retryAt: s.retryAt, now: now)),
                                )
                              : operator != null
                              ? Padding(
                                  key: ValueKey(operator),
                                  padding: const EdgeInsets.only(top: JosentTokens.spaceMd),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: _OperatorChip(t.operatorDetected(operator), operator),
                                  ),
                                )
                              : const SizedBox(key: ValueKey('none'), width: double.infinity),
                        ),
                      ),
                      const SizedBox(height: JosentTokens.spaceXl),
                      RiseIn(
                        delay: const Duration(milliseconds: 210),
                        child: Text(t.channelLabel, style: context.text.titleSmall),
                      ),
                      const SizedBox(height: JosentTokens.spaceSm),
                      RiseIn(
                        delay: const Duration(milliseconds: 250),
                        child: Row(
                          children: [
                            Expanded(
                              child: _ChannelOption(
                                icon: Icons.sms_rounded,
                                label: t.channelSms,
                                selected: s.channel == CodeChannel.sms,
                                onTap: () => context.read<SignInCubit>().channelChanged(CodeChannel.sms),
                              ),
                            ),
                            const SizedBox(width: JosentTokens.spaceMd),
                            Expanded(
                              child: _ChannelOption(
                                icon: Icons.chat_rounded,
                                label: t.channelWhatsapp,
                                selected: s.channel == CodeChannel.whatsapp,
                                iconColor: const Color(0xFF1FA855),
                                onTap: () => context.read<SignInCubit>().channelChanged(CodeChannel.whatsapp),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: JosentTokens.spaceLg),
                      RiseIn(
                        delay: const Duration(milliseconds: 290),
                        child: Container(
                          padding: const EdgeInsets.all(JosentTokens.spaceLg),
                          decoration: BoxDecoration(
                            color: context.colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(JosentTokens.radiusLg),
                            border: Border.all(color: context.colors.outlineVariant.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.lock_rounded, size: 20, color: context.colors.primary),
                              const SizedBox(width: JosentTokens.spaceMd),
                              Expanded(
                                child: Text(
                                  t.phonePrivacy,
                                  style: context.text.bodySmall?.copyWith(color: context.josent.inkMuted, height: 1.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    JosentTokens.spaceXl,
                    JosentTokens.spaceSm,
                    JosentTokens.spaceXl,
                    JosentTokens.spaceLg,
                  ),
                  child: Column(
                    children: [
                      JosentButton(
                        label: t.phoneSubmit,
                        icon: Icons.arrow_forward_rounded,
                        expand: true,
                        loading: s.sending,
                        onPressed: s.phoneValid ? _submit : null,
                      ),
                      const SizedBox(height: JosentTokens.spaceMd),
                      Text(
                        t.phoneTerms,
                        textAlign: TextAlign.center,
                        style: context.text.bodySmall?.copyWith(color: context.josent.inkMuted, fontSize: 11),
                      ),
                    ],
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

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: context.colors.primary,
          borderRadius: BorderRadius.circular(JosentTokens.radiusCard),
          boxShadow: const [BoxShadow(color: Color(0x337B4FD6), blurRadius: 24, offset: Offset(0, 10))],
        ),
        child: Icon(icon, color: context.colors.onPrimary, size: 30),
      ),
    );
  }
}

class _PhoneField extends StatelessWidget {
  const _PhoneField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.error,
    required this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final bool error;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedContainer(
      duration: JosentMotion.base(context),
      padding: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceLg, vertical: 4),
      decoration: BoxDecoration(
        color: c.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(JosentTokens.radiusCard),
        border: Border.all(color: error ? context.josent.danger : c.primary.withValues(alpha: 0.35), width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x142D1B55), blurRadius: 20, offset: Offset(0, 8))],
      ),
      child: Row(
        children: [
          // Read as part of the field's label instead.
          ExcludeSemantics(
            child: Row(
              children: [
                Text('CM', style: context.text.labelMedium?.copyWith(color: context.josent.inkMuted)),
                const SizedBox(width: 6),
                Text('+237', style: context.text.titleMedium),
              ],
            ),
          ),
          Container(
            width: 1,
            height: 32,
            margin: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceMd),
            color: c.outlineVariant,
          ),
          Expanded(
            child: Semantics(
              label: '$label (+237)',
              child: TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 +]')), LengthLimitingTextInputFormatter(17)],
                textInputAction: TextInputAction.done,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                style: josentStyle(
                  size: 22,
                  weight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: c.onSurface,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                decoration: InputDecoration(
                  hintText: hint,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OperatorChip extends StatelessWidget {
  const _OperatorChip(this.label, this.operator);

  final String label;
  final String operator;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (operator) {
      'MTN' => (const Color(0xFFFFCC00), const Color(0xFF1F1530)),
      'Orange' => (const Color(0xFFFF7900), Colors.white),
      _ => (context.colors.surfaceContainerHigh, context.colors.onSurface),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(JosentTokens.radiusPill)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle_rounded, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(
            label,
            style: josentStyle(size: 13, weight: FontWeight.w700, color: fg),
          ),
        ],
      ),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_rounded, size: 18, color: context.josent.danger),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: context.text.bodyMedium?.copyWith(color: context.josent.danger)),
          ),
        ],
      ),
    );
  }
}

class _ChannelOption extends StatelessWidget {
  const _ChannelOption({required this.icon, required this.label, required this.selected, required this.onTap, this.iconColor});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      child: PressableScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: JosentMotion.base(context),
          curve: JosentTokens.ease,
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceLg),
          decoration: BoxDecoration(
            color: selected ? c.primaryFixed.withValues(alpha: c.brightness == Brightness.light ? 0.55 : 0.25) : c.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(JosentTokens.radiusLg),
            border: Border.all(color: selected ? c.primary : c.outlineVariant.withValues(alpha: 0.6), width: selected ? 1.6 : 1),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: iconColor ?? c.primary),
              const SizedBox(width: JosentTokens.spaceSm),
              Expanded(child: Text(label, style: context.text.titleSmall)),
              AnimatedScale(
                scale: selected ? 1 : 0,
                duration: JosentMotion.base(context),
                curve: Curves.easeOutBack,
                child: Icon(Icons.check_circle_rounded, size: 20, color: c.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
