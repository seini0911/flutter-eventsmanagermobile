import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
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
import 'auth_bloc.dart';
import 'error_text.dart';
import 'phone.dart';
import 'sign_in_cubit.dart';

/// A short name for this device, shown in the account's sessions.
String deviceName() => kIsWeb ? 'Web' : switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iPhone',
      final p => p.name,
    };

/// Screen 1.3: the 6-digit code. It is checked as soon as the 6th digit is in.
class CodePage extends StatefulWidget {
  const CodePage({super.key});

  @override
  State<CodePage> createState() => _CodePageState();
}

class _CodePageState extends State<CodePage> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Redraws the countdowns (resend, lock) every second.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final auth = context.read<AuthBloc>();
    final user = await context.read<SignInCubit>().verify(device: deviceName());
    if (user != null) auth.add(AuthSignedIn(user)); // the router takes over from here
  }

  Future<void> _resend({CodeChannel? channel}) async {
    final t = L10n.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await context.read<SignInCubit>().resend(language: context.read<LanguageCubit>().state ?? 'fr', channel: channel);
    if (ok) {
      _code.clear();
      messenger.showSnackBar(SnackBar(content: Text(t.codeResent), behavior: SnackBarBehavior.floating));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final cubit = context.read<SignInCubit>();
    return BlocConsumer<SignInCubit, SignInState>(
      listenWhen: (a, b) => a.code != b.code || a.attempt != b.attempt,
      listener: (context, s) {
        if (_code.text != s.code) _code.text = s.code; // cleared after a wrong code
        if (s.error != null) WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
      },
      builder: (context, s) {
        final now = DateTime.now();
        final wait = s.resendAt == null ? 0 : secondsUntil(s.resendAt!, now);
        final canResend = cubit.canResend;
        final locked = cubit.isLocked;
        final error = visibleError(s, now);
        final channelName = s.channel == CodeChannel.sms ? t.channelSms : t.channelWhatsapp;
        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceLg),
                  child: StepHeader(
                    step: 2,
                    stepLabel: t.stepOf(2, 3),
                    backLabel: t.back,
                    onBack: () {
                      cubit.editNumber();
                      context.go(Routes.phone);
                    },
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(JosentTokens.spaceXl),
                    children: [
                      RiseIn(child: Text(t.codeTitle, style: context.text.headlineLarge)),
                      const SizedBox(height: JosentTokens.spaceSm),
                      RiseIn(
                        delay: const Duration(milliseconds: 60),
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(t.codeSentBy(channelName, CmPhone.display(s.sentTo ?? '')),
                                style: context.text.bodyLarge?.copyWith(color: context.josent.inkMuted)),
                            const SizedBox(width: 6),
                            TextButton(
                              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: const Size(0, 36)),
                              onPressed: () {
                                cubit.editNumber();
                                context.go(Routes.phone);
                              },
                              child: Text(t.codeEdit),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: JosentTokens.spaceXl),
                      RiseIn(
                        delay: const Duration(milliseconds: 110),
                        child: _Shake(
                          trigger: s.attempt,
                          child: _CodeBoxes(
                            controller: _code,
                            focus: _focus,
                            label: t.codeLabel,
                            error: error != null,
                            enabled: !s.verifying && !locked,
                            onChanged: (v) {
                              cubit.codeChanged(v);
                              if (cubit.state.codeComplete) _verify();
                            },
                          ),
                        ),
                      ),
                      SmoothSize(child: error == null
                            ? const SizedBox(width: double.infinity)
                            : Padding(
                                padding: const EdgeInsets.only(top: JosentTokens.spaceMd),
                                child: Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    signInErrorText(t, error, retryAt: s.retryAt, now: now),
                                    textAlign: TextAlign.center,
                                    style: context.text.bodyMedium?.copyWith(color: context.josent.danger),
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(height: JosentTokens.spaceXl),
                      RiseIn(
                        delay: const Duration(milliseconds: 160),
                        child: Column(
                          children: [
                            AnimatedSwitcher(
                              duration: JosentMotion.base(context),
                              child: canResend
                                  ? TextButton.icon(
                                      key: const ValueKey('resend'),
                                      onPressed: () => _resend(),
                                      icon: const Icon(Icons.refresh_rounded, size: 18),
                                      label: Text(t.codeResend),
                                    )
                                  : Padding(
                                      key: const ValueKey('wait'),
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      child: Text(t.codeResendIn(mmss(wait)),
                                          style: context.text.bodyMedium?.copyWith(color: context.josent.inkMuted)
                                              .copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                                    ),
                            ),
                            TextButton.icon(
                              onPressed: canResend
                                  ? () => _resend(channel: s.channel == CodeChannel.sms ? CodeChannel.whatsapp : CodeChannel.sms)
                                  : null,
                              icon: Icon(s.channel == CodeChannel.sms ? Icons.chat_rounded : Icons.sms_rounded, size: 18),
                              label: Text(s.channel == CodeChannel.sms ? t.codeByWhatsapp : t.codeBySms),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: JosentTokens.spaceLg),
                      RiseIn(
                        delay: const Duration(milliseconds: 200),
                        child: Container(
                          padding: const EdgeInsets.all(JosentTokens.spaceMd),
                          decoration: BoxDecoration(
                            color: context.josent.goldFixed.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(JosentTokens.radiusMd),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.shield_outlined, size: 18, color: context.josent.goldDeep),
                              const SizedBox(width: JosentTokens.spaceSm),
                              Expanded(child: Text(t.codeLockNote, style: context.text.bodySmall?.copyWith(color: context.josent.goldDeep))),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(JosentTokens.spaceXl, JosentTokens.spaceSm, JosentTokens.spaceXl, JosentTokens.spaceLg),
                  child: JosentButton(
                    label: t.codeVerify,
                    expand: true,
                    loading: s.verifying,
                    onPressed: s.codeComplete && !locked ? _verify : null,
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

/// Six boxes over one invisible text field: the field takes the keyboard,
/// paste and the SMS one-time-code autofill; the boxes show the digits.
class _CodeBoxes extends StatelessWidget {
  const _CodeBoxes({required this.controller, required this.focus, required this.label, required this.error, required this.enabled, required this.onChanged});

  final TextEditingController controller;
  final FocusNode focus;
  final String label;
  final bool error;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Stack(
      children: [
        ValueListenableBuilder(
          valueListenable: controller,
          builder: (context, value, _) => ListenableBuilder(
            listenable: focus,
            builder: (context, _) => Row(
              children: [
                for (var i = 0; i < 6; i++) ...[
                  if (i > 0) const SizedBox(width: JosentTokens.spaceSm),
                  Expanded(child: _box(context, c, value.text, i)),
                ],
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            alwaysIncludeSemantics: true, // invisible, but screen readers must reach it
            child: TextField(
              controller: controller,
              focusNode: focus,
              autofocus: true,
              enabled: enabled,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              showCursor: false,
              enableInteractiveSelection: false,
              onChanged: onChanged,
              decoration: InputDecoration(labelText: label, border: InputBorder.none, filled: false),
            ),
          ),
        ),
      ],
    );
  }

  Widget _box(BuildContext context, ColorScheme c, String text, int i) {
    final filled = i < text.length;
    final active = focus.hasFocus && (i == text.length || (i == 5 && text.length == 6));
    final border = error ? context.josent.danger : active ? c.primary : filled ? c.primary.withValues(alpha: 0.4) : c.outlineVariant;
    return AspectRatio(
      aspectRatio: 0.82,
      child: AnimatedContainer(
        duration: JosentMotion.fast(context),
        curve: JosentTokens.ease,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? c.primaryFixed.withValues(alpha: c.brightness == Brightness.light ? 0.4 : 0.2) : c.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(JosentTokens.radiusMd),
          border: Border.all(color: border, width: active ? 2 : 1.4),
        ),
        child: AnimatedSwitcher(
          duration: JosentMotion.fast(context),
          transitionBuilder: (child, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: child)),
          child: filled
              ? Text(text[i], key: ValueKey('$i${text[i]}'), style: josentStyle(size: 26, weight: FontWeight.w700, display: true, color: c.onSurface))
              : active
                  ? _Caret(key: const ValueKey('caret'), color: c.primary)
                  : const SizedBox.shrink(),
        ),
      ),
    );
  }
}

class _Caret extends StatefulWidget {
  const _Caret({super.key, required this.color});

  final Color color;

  @override
  State<_Caret> createState() => _CaretState();
}

class _CaretState extends State<_Caret> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (JosentMotion.reduced(context)) {
      _c.value = 1;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _c, child: Container(width: 2, height: 26, color: widget.color));
}

/// Shakes its child sideways each time [trigger] changes (a wrong code).
class _Shake extends StatelessWidget {
  const _Shake({required this.trigger, required this.child});

  final int trigger;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (trigger == 0 || JosentMotion.reduced(context)) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(trigger),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 480),
      builder: (context, v, child) => Transform.translate(offset: Offset(math.sin(v * math.pi * 6) * 10 * (1 - v), 0), child: child),
      child: child,
    );
  }
}
