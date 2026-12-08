import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design/design.dart';

const aubergine = Color(0xFF2D1B55);
const violet = Color(0xFF7B4FD6);
const goldAccent = Color(0xFFF5A524);

/// "JOSENT" with the gold dot, as on the welcome screens.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 28, this.color = Colors.white});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'JOSENT',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('JOSENT', style: josentStyle(size: size, weight: FontWeight.w800, display: true, letterSpacing: -0.5, color: color)),
          Padding(
            padding: EdgeInsets.only(left: size * 0.08, top: size * 0.08),
            child: Container(width: size * 0.26, height: size * 0.26, decoration: const BoxDecoration(color: goldAccent, shape: BoxShape.circle)),
          ),
        ],
      ),
    );
  }
}

/// The deep violet backdrop of the welcome screens: a diagonal gradient with
/// soft light blobs drifting slowly (still when motion is reduced).
class BrandBackdrop extends StatefulWidget {
  const BrandBackdrop({super.key, required this.child});

  final Widget child;

  @override
  State<BrandBackdrop> createState() => _BrandBackdropState();
}

class _BrandBackdropState extends State<BrandBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 14));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (JosentMotion.reduced(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [aubergine, Color(0xFF4A2A8F), violet]),
      ),
      // The content sets the size (full screen, or a header); the blobs fill it.
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => CustomPaint(painter: _BlobsPainter(_c.value)),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _BlobsPainter extends CustomPainter {
  _BlobsPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final a = t * 2 * math.pi;
    void blob(Offset centre, double radius, Color color) {
      final paint = Paint()
        ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: centre, radius: radius));
      canvas.drawCircle(centre, radius, paint);
    }

    final w = size.width, h = size.height;
    blob(Offset(w * (0.15 + 0.06 * math.sin(a)), h * (0.18 + 0.04 * math.cos(a))), w * 0.55, const Color(0x55B48CFF));
    blob(Offset(w * (0.9 + 0.05 * math.cos(a)), h * (0.1 + 0.05 * math.sin(a))), w * 0.45, const Color(0x44F5A524));
    blob(Offset(w * (0.75 + 0.07 * math.sin(a + 1)), h * (0.55 + 0.04 * math.cos(a + 1))), w * 0.6, const Color(0x337B4FD6));
  }

  @override
  bool shouldRepaint(_BlobsPainter old) => old.t != t;
}

/// The FR | EN switch in the top corner of the sign-in screens.
class LanguageToggle extends StatelessWidget {
  const LanguageToggle({super.key, required this.current, required this.onChanged, this.onDark = false, required this.label});

  final String current;
  final ValueChanged<String> onChanged;
  final bool onDark;
  final String label;

  @override
  Widget build(BuildContext context) {
    final fg = onDark ? Colors.white : context.colors.primary;
    final bg = onDark ? Colors.white.withValues(alpha: 0.12) : context.colors.surfaceContainerLowest;
    Widget option(String code) {
      final selected = code == current;
      return Semantics(
        button: true,
        selected: selected,
        label: '$label: ${code.toUpperCase()}',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: selected ? null : () => onChanged(code),
          child: AnimatedContainer(
            duration: JosentMotion.base(context),
            curve: JosentTokens.ease,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? (onDark ? Colors.white.withValues(alpha: 0.22) : context.colors.primaryFixed) : Colors.transparent,
              borderRadius: BorderRadius.circular(JosentTokens.radiusPill),
            ),
            child: Text(code.toUpperCase(),
                style: josentStyle(size: 13, weight: selected ? FontWeight.w800 : FontWeight.w500, color: fg.withValues(alpha: selected ? 1 : 0.7))),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(JosentTokens.radiusPill),
        border: Border.all(color: onDark ? Colors.white.withValues(alpha: 0.2) : context.colors.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [option('fr'), option('en')]),
    );
  }
}

/// Back button, "Step n of 3" with a progress bar, and an optional trailing widget.
class StepHeader extends StatelessWidget {
  const StepHeader({super.key, required this.step, this.total = 3, this.onBack, this.trailing, required this.stepLabel, required this.backLabel});

  final int step;
  final int total;
  final VoidCallback? onBack;
  final Widget? trailing;
  final String stepLabel;
  final String backLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Align(
              alignment: Alignment.centerLeft,
              child: onBack == null
                  ? null
                  : IconButton.filledTonal(
                      tooltip: backLabel,
                      onPressed: onBack,
                      style: IconButton.styleFrom(backgroundColor: context.colors.surfaceContainerLowest),
                      icon: Icon(Icons.chevron_left_rounded, color: context.colors.onSurface),
                    ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(stepLabel, style: context.text.labelMedium?.copyWith(color: context.josent.inkMuted)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (var i = 1; i <= total; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: i < step ? 1 : 0, end: i <= step ? 1 : 0),
                              duration: JosentMotion.slow(context),
                              curve: JosentTokens.ease,
                              builder: (context, v, _) => LinearProgressIndicator(
                                value: v,
                                minHeight: 5,
                                backgroundColor: context.colors.surfaceContainerHigh,
                                color: context.colors.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(width: 96, child: Align(alignment: Alignment.centerRight, child: trailing)),
        ],
      ),
    );
  }
}
