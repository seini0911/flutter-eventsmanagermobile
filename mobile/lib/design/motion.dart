import 'dart:async';

import 'package:flutter/widgets.dart';

import 'tokens.g.dart';

/// Motion that respects the system "reduce motion" setting: every duration
/// becomes zero, so widgets jump to their final state.
abstract final class JosentMotion {
  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration fast(BuildContext context) => reduced(context) ? Duration.zero : JosentTokens.durationFast;
  static Duration base(BuildContext context) => reduced(context) ? Duration.zero : JosentTokens.durationBase;
  static Duration slow(BuildContext context) => reduced(context) ? Duration.zero : JosentTokens.durationSlow;
}

/// Fades and lifts its child into place once, like the web's `animate-rise`.
/// Use [delay] to stagger items in a list.
class RiseIn extends StatefulWidget {
  const RiseIn({super.key, required this.child, this.delay = Duration.zero});

  final Widget child;
  final Duration delay;

  @override
  State<RiseIn> createState() => _RiseInState();
}

class _RiseInState extends State<RiseIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: JosentTokens.durationSlow);
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: JosentTokens.ease);
  bool _started = false;
  Timer? _delay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (JosentMotion.reduced(context)) {
      _c.value = 1;
    } else if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      _delay = Timer(widget.delay, _c.forward);
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(offset: Offset(0, (1 - _t.value) * JosentTokens.riseDistance), child: child),
      ),
    );
  }
}

/// Shrinks slightly while pressed: tactile feedback without layout changes.
class PressableScale extends StatefulWidget {
  const PressableScale({super.key, required this.child, this.onTap, this.scale = 0.97});

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap != null && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: JosentMotion.fast(context),
        curve: JosentTokens.ease,
        child: widget.child,
      ),
    );
  }
}

/// Animates its size when its child changes size. With reduced motion it
/// simply follows the child (a zero-length AnimatedSize is not allowed).
class SmoothSize extends StatelessWidget {
  const SmoothSize({super.key, required this.child, this.alignment = Alignment.topCenter});

  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    if (JosentMotion.reduced(context)) return child;
    return AnimatedSize(duration: JosentTokens.durationBase, curve: JosentTokens.ease, alignment: alignment, child: child);
  }
}
