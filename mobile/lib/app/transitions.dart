import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../design/design.dart';

/// How a page enters. Every kind collapses to an instant change when the
/// system asks for reduced motion.
enum PageMotion {
  /// Forward and back within a flow (sign-in steps): pages slide and fade along the x axis.
  sharedAxis,

  /// Between unrelated places (into the app, out of it): fade out, then fade and grow in.
  fadeThrough,

  /// The first screen: a soft fade and lift.
  fadeIn,
}

const _duration = Duration(milliseconds: 420);

CustomTransitionPage<void> motionPage(GoRouterState state, Widget child, {PageMotion motion = PageMotion.sharedAxis}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    name: state.name,
    child: child,
    transitionDuration: _duration,
    reverseTransitionDuration: _duration,
    transitionsBuilder: (context, animation, secondary, child) {
      if (JosentMotion.reduced(context)) return child;
      return switch (motion) {
        PageMotion.sharedAxis => SharedAxisTransition(
            animation: animation,
            secondaryAnimation: secondary,
            transitionType: SharedAxisTransitionType.horizontal,
            fillColor: Colors.transparent,
            child: child,
          ),
        PageMotion.fadeThrough => FadeThroughTransition(
            animation: animation,
            secondaryAnimation: secondary,
            fillColor: Colors.transparent,
            child: child,
          ),
        PageMotion.fadeIn => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: JosentTokens.ease),
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.03), end: Offset.zero)
                  .animate(CurvedAnimation(parent: animation, curve: JosentTokens.ease)),
              child: child,
            ),
          ),
      };
    },
  );
}

/// Keeps every tab alive (like an IndexedStack) and fades through to the
/// selected one: the old tab fades out while the new one fades and grows in.
class FadeThroughTabs extends StatefulWidget {
  const FadeThroughTabs({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<FadeThroughTabs> createState() => _FadeThroughTabsState();
}

class _FadeThroughTabsState extends State<FadeThroughTabs> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 300), value: 1);
  late int _previous = widget.index;

  @override
  void didUpdateWidget(FadeThroughTabs old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _previous = old.index;
      if (JosentMotion.reduced(context)) {
        _c.value = 1;
      } else {
        _c.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        return Stack(
          fit: StackFit.expand,
          children: [
            for (var i = 0; i < widget.children.length; i++)
              _tab(i, t),
          ],
        );
      },
    );
  }

  Widget _tab(int i, double t) {
    final current = i == widget.index;
    final leaving = i == _previous && !current && t < 1;
    final visible = current || leaving;
    // Fade-through: the outgoing tab fades over the first 35%, the incoming one after it.
    final double opacity = current
        ? Curves.easeOut.transform(((t - 0.35) / 0.65).clamp(0.0, 1.0))
        : leaving
            ? 1 - Curves.easeIn.transform((t / 0.35).clamp(0.0, 1.0))
            : 0;
    final scale = current ? 0.94 + 0.06 * Curves.easeOut.transform(((t - 0.35) / 0.65).clamp(0.0, 1.0)) : 1.0;
    return Offstage(
      offstage: !visible,
      child: TickerMode(
        enabled: current,
        child: ExcludeSemantics(
          excluding: !current,
          child: IgnorePointer(
            ignoring: !current,
            child: Opacity(opacity: opacity, child: Transform.scale(scale: scale, child: widget.children[i])),
          ),
        ),
      ),
    );
  }
}
