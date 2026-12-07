// GENERATED from design/tokens.json by design/generate.mjs. Do not edit.
// ignore_for_file: public_member_api_docs
import 'package:flutter/animation.dart';

/// Colours for one brightness.
class JosentPalette {
  const JosentPalette({
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.primaryFixed,
    required this.primaryFixedDim,
    required this.gold,
    required this.onGold,
    required this.goldDeep,
    required this.goldFixed,
    required this.success,
    required this.successFixed,
    required this.danger,
    required this.dangerFixed,
    required this.surface,
    required this.surfaceLow,
    required this.surfaceContainer,
    required this.surfaceHigh,
    required this.card,
    required this.ink,
    required this.inkMuted,
    required this.outline,
  });
  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color primaryFixed;
  final Color primaryFixedDim;
  final Color gold;
  final Color onGold;
  final Color goldDeep;
  final Color goldFixed;
  final Color success;
  final Color successFixed;
  final Color danger;
  final Color dangerFixed;
  final Color surface;
  final Color surfaceLow;
  final Color surfaceContainer;
  final Color surfaceHigh;
  final Color card;
  final Color ink;
  final Color inkMuted;
  final Color outline;
}

abstract final class JosentTokens {
  static const light = JosentPalette(
    primary: Color(0xFF6233BC),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFF7B4FD6),
    onPrimaryContainer: Color(0xFFFFFFFF),
    primaryFixed: Color(0xFFEADDFF),
    primaryFixedDim: Color(0xFFD1BCFF),
    gold: Color(0xFFFFAD2E),
    onGold: Color(0xFF1B1B21),
    goldDeep: Color(0xFF835400),
    goldFixed: Color(0xFFFFDDB5),
    success: Color(0xFF005F49),
    successFixed: Color(0xFF76F9CF),
    danger: Color(0xFFBA1A1A),
    dangerFixed: Color(0xFFFFDAD6),
    surface: Color(0xFFFBF8FF),
    surfaceLow: Color(0xFFF5F2FB),
    surfaceContainer: Color(0xFFEFECF5),
    surfaceHigh: Color(0xFFEAE7F0),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF1B1B21),
    inkMuted: Color(0xFF4A4453),
    outline: Color(0xFFCBC3D6),
  );
  static const dark = JosentPalette(
    primary: Color(0xFFD1BCFF),
    onPrimary: Color(0xFF370094),
    primaryContainer: Color(0xFF5A2BB3),
    onPrimaryContainer: Color(0xFFEADDFF),
    primaryFixed: Color(0xFFEADDFF),
    primaryFixedDim: Color(0xFFD1BCFF),
    gold: Color(0xFFFFB95C),
    onGold: Color(0xFF2A1700),
    goldDeep: Color(0xFFFFDDB5),
    goldFixed: Color(0xFF633F00),
    success: Color(0xFF56DCB4),
    successFixed: Color(0xFF00513E),
    danger: Color(0xFFFFB4AB),
    dangerFixed: Color(0xFF93000A),
    surface: Color(0xFF131318),
    surfaceLow: Color(0xFF1B1B21),
    surfaceContainer: Color(0xFF1F1F25),
    surfaceHigh: Color(0xFF2A292F),
    card: Color(0xFF1F1F25),
    ink: Color(0xFFE4E1E9),
    inkMuted: Color(0xFFCBC3D6),
    outline: Color(0xFF494551),
  );

  static const fontDisplay = 'Plus Jakarta Sans';
  static const fontBody = 'Inter';

  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusCard = 20;
  static const double radiusPill = 999;
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 24;
  static const double space2xl = 32;
  static const double space3xl = 48;

  static const durationFast = Duration(milliseconds: 150);
  static const durationBase = Duration(milliseconds: 240);
  static const durationSlow = Duration(milliseconds: 420);
  static const ease = Cubic(0.2, 0.8, 0.2, 1);
  static const double riseDistance = 8;
}
