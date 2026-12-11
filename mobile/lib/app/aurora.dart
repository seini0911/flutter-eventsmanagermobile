import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../design/design.dart';
import 'brand.dart';

/// The top of a main page: the animated violet backdrop, a faint grid, an
/// eyebrow with a live dot, a large title, and optional glass content below
/// (stats, a search field…). Scrolls with the page.
class AuroraHeader extends StatelessWidget {
  const AuroraHeader({super.key, required this.title, this.eyebrow, this.subtitle, this.trailing, this.leading, this.bottom});

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final Widget? trailing;
  final Widget? leading;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: BrandBackdrop(
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _GridPainter())),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(JosentTokens.spaceXl, JosentTokens.spaceMd, JosentTokens.spaceXl, JosentTokens.spaceXl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (leading != null) ...[leading!, const SizedBox(width: JosentTokens.spaceSm)],
                        if (eyebrow != null) Flexible(child: RiseIn(child: Eyebrow(eyebrow!))) else const Spacer(),
                        if (eyebrow != null) const Spacer(),
                        if (trailing != null) trailing!,
                      ],
                    ),
                    const SizedBox(height: JosentTokens.spaceMd),
                    RiseIn(
                      delay: const Duration(milliseconds: 60),
                      child: Semantics(
                        header: true,
                        container: true,
                        child: ShaderMask(
                          blendMode: BlendMode.srcIn,
                          shaderCallback: (r) => const LinearGradient(colors: [Colors.white, Color(0xFFE3D4FF)]).createShader(r),
                          child: Text(
                            title,
                            style: josentStyle(size: 30, weight: FontWeight.w800, display: true, height: 1.1, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: JosentTokens.spaceXs),
                      RiseIn(
                        delay: const Duration(milliseconds: 100),
                        child: Text(subtitle!, style: josentStyle(size: 14, height: 1.4, color: Colors.white.withValues(alpha: 0.78))),
                      ),
                    ],
                    if (bottom != null) ...[
                      const SizedBox(height: JosentTokens.spaceLg),
                      RiseIn(delay: const Duration(milliseconds: 140), child: bottom!),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small uppercase label with a softly pulsing gold dot.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PulseDot(),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text.toUpperCase(),
              overflow: TextOverflow.ellipsis,
              style: josentStyle(size: 11, weight: FontWeight.w700, letterSpacing: 1.4, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

/// A gold dot that breathes; still when motion is reduced.
class PulseDot extends StatefulWidget {
  const PulseDot({super.key, this.color = goldAccent, this.size = 7});

  final Color color;
  final double size;

  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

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
    final s = widget.size;
    return SizedBox(
      width: s * 2.4,
      height: s * 2.4,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: s * (1 + 1.4 * _c.value),
              height: s * (1 + 1.4 * _c.value),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withValues(alpha: 0.45 * (1 - _c.value)),
              ),
            ),
            Container(
              width: s,
              height: s,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
                boxShadow: [BoxShadow(color: widget.color.withValues(alpha: 0.8), blurRadius: 8)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Translucent panel for content on the violet backdrop.
class GlassPanel extends StatelessWidget {
  const GlassPanel({super.key, required this.child, this.padding = const EdgeInsets.all(JosentTokens.spaceLg), this.radius = 20});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0.06)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.20)),
      ),
      child: child,
    );
  }
}

/// A number and its label on the backdrop, e.g. "3 · À venir".
class GlassStat extends StatelessWidget {
  const GlassStat({super.key, required this.value, required this.label, this.accent = false});

  final String value;
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: GlassPanel(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        radius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: josentStyle(size: 22, weight: FontWeight.w800, display: true, color: accent ? goldAccent : Colors.white),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: josentStyle(size: 11.5, weight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.75)),
            ),
          ],
        ),
      ),
    );
  }
}

/// A round button on the backdrop.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      shape: CircleBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.2))),
      child: IconButton(
        icon: Icon(icon, color: Colors.white),
        tooltip: tooltip,
        onPressed: onPressed,
      ),
    );
  }
}

/// Initials (or a person icon) inside a slowly turning violet-and-gold ring.
class RingAvatar extends StatefulWidget {
  const RingAvatar({super.key, required this.initials, this.size = 96});

  final String initials;
  final double size;

  @override
  State<RingAvatar> createState() => _RingAvatarState();
}

class _RingAvatarState extends State<RingAvatar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6));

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
    final s = widget.size;
    return SizedBox(
      width: s,
      height: s,
      child: Stack(
        alignment: Alignment.center,
        children: [
          RotationTransition(
            turns: _c,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const SweepGradient(colors: [goldAccent, Color(0xFFB48CFF), Colors.white, goldAccent]),
                boxShadow: [BoxShadow(color: goldAccent.withValues(alpha: 0.35), blurRadius: 24)],
              ),
            ),
          ),
          Container(
            width: s - 8,
            height: s - 8,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [violet, aubergine], begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: widget.initials.isEmpty
                ? Icon(Icons.person_rounded, color: Colors.white, size: s * 0.45)
                : Text(
                    widget.initials,
                    style: josentStyle(size: s * 0.34, weight: FontWeight.w800, display: true, color: Colors.white),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Thin lines fading towards the top: a quiet "tech" texture on the backdrop.
class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const step = 28.0;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [Colors.white.withValues(alpha: 0.10), Colors.white.withValues(alpha: 0)],
      ).createShader(Offset.zero & size)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = size.height; y > 0; y -= step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
}

// The bar's icon row: where the icons and the sliding pill sit.
const _navIconTop = 9.0, _navIconBox = 32.0;

/// One destination of [JosentNavBar].
typedef NavItem = ({IconData icon, IconData selectedIcon, String label, String? semanticLabel});

/// The floating bottom bar: a rounded, softly glowing surface over the page,
/// with a violet pill that slides to the selected tab. Labels stay on one line.
class JosentNavBar extends StatelessWidget {
  const JosentNavBar({super.key, required this.items, required this.selected, required this.onSelected});

  final List<NavItem> items;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final n = items.length;
    final duration = JosentMotion.slow(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, math.max(bottom, 10)),
      child: Semantics(
        role: SemanticsRole.tabBar,
        container: true,
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            color: context.colors.surface.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: violet.withValues(alpha: 0.10)),
            boxShadow: [
              BoxShadow(color: violet.withValues(alpha: 0.18), blurRadius: 30, offset: const Offset(0, 12)),
              BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 6, offset: const Offset(0, 2)),
            ],
          ),
          child: Stack(
            children: [
              // The sliding glow behind the selected icon (the label below stays readable).
              AnimatedAlign(
                duration: duration,
                curve: Curves.easeOutBack,
                alignment: Alignment(n == 1 ? 0 : -1 + 2 * selected / (n - 1), -1),
                child: FractionallySizedBox(
                  widthFactor: 1 / n,
                  child: Padding(
                    padding: const EdgeInsets.only(top: _navIconTop),
                    child: Center(
                      heightFactor: 1,
                      child: Container(
                        width: 52,
                        height: _navIconBox,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          gradient: const LinearGradient(colors: [violet, Color(0xFF5B34B5)]),
                          boxShadow: [BoxShadow(color: violet.withValues(alpha: 0.45), blurRadius: 14, offset: const Offset(0, 4))],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (i, item) in items.indexed)
                    Expanded(
                      child: _NavButton(item: item, selected: i == selected, onTap: () => onSelected(i)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.selected, required this.onTap});

  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final duration = JosentMotion.base(context);
    final muted = context.josent.inkMuted;
    return Semantics(
      role: SemanticsRole.tab,
      selected: selected,
      label: item.semanticLabel ?? item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        highlightShape: BoxShape.rectangle,
        containedInkWell: false,
        child: Column(
          children: [
            const SizedBox(height: _navIconTop),
            SizedBox(
              height: _navIconBox,
              child: Center(
                child: AnimatedScale(
                  scale: selected ? 1.08 : 1,
                  duration: duration,
                  curve: JosentTokens.ease,
                  child: AnimatedSwitcher(
                    duration: duration,
                    child: Icon(selected ? item.selectedIcon : item.icon, key: ValueKey(selected), size: 22, color: selected ? Colors.white : muted),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: duration,
              style: josentStyle(size: 11, weight: selected ? FontWeight.w800 : FontWeight.w500, color: selected ? violet : muted),
              child: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two or three choices on the backdrop, with a white thumb that slides to
/// the selected one.
class GlassSegmented extends StatelessWidget {
  const GlassSegmented({super.key, required this.labels, required this.selected, required this.onSelected});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final n = labels.length;
    return GlassPanel(
      padding: const EdgeInsets.all(4),
      radius: 999,
      child: SizedBox(
        height: 40,
        child: Stack(
          children: [
            AnimatedAlign(
              duration: JosentMotion.slow(context),
              curve: Curves.easeOutCubic,
              alignment: Alignment(n == 1 ? 0 : -1 + 2 * selected / (n - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / n,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, 3))],
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final (i, label) in labels.indexed)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == selected,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelected(i),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: JosentMotion.base(context),
                            style: josentStyle(size: 13.5, weight: FontWeight.w800, color: i == selected ? violet : Colors.white),
                            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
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
    );
  }
}
