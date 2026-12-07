import 'package:flutter/material.dart';
import 'package:josent/design/tokens.g.dart';

/// Legacy colour names used by the early screens, now mapped to the brand
/// tokens. New code reads colours from the theme (`context.colors`,
/// `context.josent`) so that dark mode works.
abstract final class AppColors {
  static final Color primaryDeepColor = JosentTokens.light.primary;
  static final Color primaryColor = JosentTokens.light.primary;
  static final Color primaryLightColor1 = JosentTokens.light.primaryContainer;
  static final Color primaryLightColor = JosentTokens.light.primaryFixedDim;
  static final Color primaryTextColor = JosentTokens.light.ink;
}
