import 'package:flutter/material.dart';

import 'motion.dart';
import 'theme.dart';
import 'tokens.g.dart';

enum JosentButtonKind { primary, secondary, ghost, gold }

/// The app's button. Shows a spinner and ignores taps while [loading].
class JosentButton extends StatelessWidget {
  const JosentButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = JosentButtonKind.primary,
    this.icon,
    this.loading = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final JosentButtonKind kind;
  final IconData? icon;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final onTap = loading ? null : onPressed;
    final fg = switch (kind) {
      JosentButtonKind.primary => context.colors.onPrimary,
      JosentButtonKind.gold => context.josent.onGold,
      _ => context.colors.primary,
    };
    final child = AnimatedSwitcher(
      duration: JosentMotion.fast(context),
      child: loading
          ? SizedBox.square(
              key: const ValueKey('loading'),
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: fg),
            )
          : Row(
              key: const ValueKey('label'),
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: JosentTokens.spaceSm)],
                Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
              ],
            ),
    );
    final Widget button = switch (kind) {
      JosentButtonKind.primary => FilledButton(onPressed: onTap, child: child),
      JosentButtonKind.gold => FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(backgroundColor: context.josent.gold, foregroundColor: context.josent.onGold),
          child: child,
        ),
      JosentButtonKind.secondary => OutlinedButton(onPressed: onTap, child: child),
      JosentButtonKind.ghost => TextButton(onPressed: onTap, child: child),
    };
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: loading ? '$label…' : null,
      child: expand ? SizedBox(width: double.infinity, child: button) : button,
    );
  }
}

/// Labelled text field with an optional hint and error text below it.
class JosentTextField extends StatelessWidget {
  const JosentTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.error,
    this.prefix,
    this.keyboardType,
    this.autofillHints,
    this.obscure = false,
    this.onChanged,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? error;
  final String? prefix;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final bool obscure;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The field carries the label for screen readers; the visible one is for sight only.
        ExcludeSemantics(child: Text(label, style: context.text.titleSmall)),
        const SizedBox(height: 6),
        Semantics(
          label: label,
          child: TextField(
          controller: controller,
          keyboardType: keyboardType,
          autofillHints: autofillHints,
          obscureText: obscure,
          onChanged: onChanged,
          style: context.text.bodyLarge,
          decoration: InputDecoration(hintText: hint, errorText: error, prefixText: prefix),
          ),
        ),
      ],
    );
  }
}

/// A rounded surface for grouped content; tappable cards scale when pressed.
class JosentCard extends StatelessWidget {
  const JosentCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(JosentTokens.spaceLg)});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final card = Card(child: Padding(padding: padding, child: child));
    if (onTap == null) return card;
    // One button for screen readers, named by the card's content.
    return Semantics(button: true, container: true, child: PressableScale(onTap: onTap, child: card));
  }
}

enum PillTone { neutral, primary, success, warning, danger }

/// Small status label, e.g. "En vérification", "Payé".
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.tone = PillTone.neutral});

  final String label;
  final PillTone tone;

  @override
  Widget build(BuildContext context) {
    final j = context.josent;
    final c = context.colors;
    final (bg, fg) = switch (tone) {
      PillTone.neutral => (c.surfaceContainerHigh, j.inkMuted),
      PillTone.primary => (c.primaryFixed, c.brightness == Brightness.light ? c.primary : c.onPrimary),
      PillTone.success => (j.successFixed, j.success),
      PillTone.warning => (j.goldFixed, j.goldDeep),
      PillTone.danger => (j.dangerFixed, j.danger),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceMd, vertical: JosentTokens.spaceXs),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(JosentTokens.radiusPill)),
      child: Text(label, style: context.text.labelSmall?.copyWith(color: fg)),
    );
  }
}

/// Placeholder block while content loads. Pulses gently unless motion is reduced.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height = 16, this.radius = JosentTokens.radiusSm});

  final double? width;
  final double height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (JosentMotion.reduced(context)) {
      _c.stop();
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
  Widget build(BuildContext context) {
    final base = context.colors.surfaceContainerHigh;
    return Semantics(
      label: 'Chargement',
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.55, end: 1).animate(_c),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(color: base, borderRadius: BorderRadius.circular(widget.radius)),
        ),
      ),
    );
  }
}

/// Friendly empty or error state with an optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(JosentTokens.spaceXl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: context.colors.primaryFixed, borderRadius: BorderRadius.circular(JosentTokens.radiusLg)),
            child: Icon(icon, size: 30, color: context.colors.brightness == Brightness.light ? context.colors.primary : context.colors.onPrimary),
          ),
          const SizedBox(height: JosentTokens.spaceLg),
          Text(title, style: context.text.titleLarge, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: JosentTokens.spaceSm),
            Text(message!, style: context.text.bodyMedium?.copyWith(color: context.josent.inkMuted), textAlign: TextAlign.center),
          ],
          if (action != null) ...[const SizedBox(height: JosentTokens.spaceXl), action!],
        ],
      ),
    );
  }
}
