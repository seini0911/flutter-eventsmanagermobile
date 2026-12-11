import 'package:flutter/material.dart';

import '../../api/events_api.dart';
import '../../l10n/gen/app_localizations.dart';

/// Each kind of event has its icon and its colours, used for covers.
IconData typeIcon(EventType t) => switch (t) {
  EventType.wedding => Icons.favorite_rounded,
  EventType.dot => Icons.diversity_3_rounded,
  EventType.birthday => Icons.cake_rounded,
  EventType.baptism => Icons.water_drop_rounded,
  EventType.funeral => Icons.local_florist_rounded,
  EventType.corporate => Icons.business_center_rounded,
  EventType.other => Icons.celebration_rounded,
};

List<Color> typeColors(EventType t) => switch (t) {
  EventType.wedding => const [Color(0xFF7B4FD6), Color(0xFFE0569B)],
  EventType.dot => const [Color(0xFF5B34B5), Color(0xFFF5A524)],
  EventType.birthday => const [Color(0xFFF26B5B), Color(0xFFF5A524)],
  EventType.baptism => const [Color(0xFF2F80ED), Color(0xFF56CCF2)],
  EventType.funeral => const [Color(0xFF3B3355), Color(0xFF6E6490)],
  EventType.corporate => const [Color(0xFF1F3B73), Color(0xFF2FB5A3)],
  EventType.other => const [Color(0xFF2D1B55), Color(0xFF7B4FD6)],
};

/// "à 3 km", "tout près".
String distanceText(L10n t, double? km) {
  if (km == null) return '';
  if (km < 1) return t.distanceClose;
  return t.distanceKm(km < 10 ? km.toStringAsFixed(1).replaceAll('.0', '') : km.round().toString());
}

/// A gradient tile with the type's icon and soft light circles.
class TypeCover extends StatelessWidget {
  const TypeCover({super.key, required this.type, this.height = 120, this.radius = 20, this.child, this.iconSize = 44});

  final EventType type;
  final double height;
  final double radius;
  final double iconSize;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = typeColors(type);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c),
        ),
        child: Stack(
          children: [
            Positioned(right: -30, top: -30, child: _circle(120, 0.14)),
            Positioned(left: -20, bottom: -40, child: _circle(100, 0.10)),
            Positioned(
              right: 16,
              bottom: 12,
              child: Icon(typeIcon(type), size: iconSize, color: Colors.white.withValues(alpha: 0.9)),
            ),
            if (child != null) child!,
          ],
        ),
      ),
    );
  }

  static Widget _circle(double size, double alpha) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: alpha),
    ),
  );
}
