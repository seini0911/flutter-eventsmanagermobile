import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:josent/design/design.dart';

/// WCAG 2.x contrast ratio between two opaque colours.
double contrast(Color a, Color b) {
  double lum(Color c) {
    double ch(double v) => v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
  }

  final l1 = lum(a), l2 = lum(b);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

Widget app(Widget home, {ThemeData? theme, bool reduceMotion = false}) => MaterialApp(
      theme: theme ?? JosentTheme.light(),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
          child: home,
        ),
      ),
    );

void main() {
  group('tokens meet WCAG AA contrast', () {
    for (final (name, p) in [('light', JosentTokens.light), ('dark', JosentTokens.dark)]) {
      final pairs = <String, (Color, Color, double)>{
        'ink on surface': (p.ink, p.surface, 4.5),
        'ink on card': (p.ink, p.card, 4.5),
        'muted ink on surface': (p.inkMuted, p.surface, 4.5),
        'on-primary on primary': (p.onPrimary, p.primary, 4.5),
        'on-gold on gold': (p.onGold, p.gold, 4.5),
        'danger on card': (p.danger, p.card, 4.5),
        'success text on success-fixed': (p.success, p.successFixed, 4.5),
        'gold-deep on gold-fixed': (p.goldDeep, p.goldFixed, 4.5),
      };
      pairs.forEach((label, v) {
        test('$name: $label', () {
          final ratio = contrast(v.$1, v.$2);
          expect(ratio, greaterThanOrEqualTo(v.$3), reason: '${ratio.toStringAsFixed(2)}:1');
        });
      });
    }
  });

  test('themes use the brand colours and bundled fonts', () {
    final light = JosentTheme.light();
    final dark = JosentTheme.dark();
    expect(light.colorScheme.primary, JosentTokens.light.primary);
    expect(dark.colorScheme.primary, JosentTokens.dark.primary);
    expect(dark.brightness, Brightness.dark);
    expect(light.textTheme.bodyLarge!.fontFamily, JosentTokens.fontBody);
    expect(light.textTheme.headlineSmall!.fontFamily, JosentTokens.fontDisplay);
    // Variable fonts: the weight axis follows the style's weight.
    expect(light.textTheme.titleMedium!.fontVariations, [const FontVariation.weight(600)]);
    expect(light.extension<JosentColors>(), isNotNull);
  });

  testWidgets('reduce motion: RiseIn shows its child at once', (tester) async {
    await tester.pumpWidget(app(const RiseIn(child: Text('salut')), reduceMotion: true));
    final opacity = tester.widget<Opacity>(find.ancestor(of: find.text('salut'), matching: find.byType(Opacity)));
    expect(opacity.opacity, 1);
  });

  testWidgets('RiseIn animates from transparent to opaque', (tester) async {
    await tester.pumpWidget(app(const RiseIn(child: Text('salut'))));
    Opacity current() => tester.widget<Opacity>(find.ancestor(of: find.text('salut'), matching: find.byType(Opacity)));
    expect(current().opacity, lessThan(0.1));
    await tester.pumpAndSettle();
    expect(current().opacity, 1);
  });

  testWidgets('a loading button ignores taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(app(Scaffold(
      body: Center(child: JosentButton(label: 'Payer', loading: true, onPressed: () => taps++)),
    )));
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    expect(taps, 0);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  for (final (name, theme) in [('light', JosentTheme.light()), ('dark', JosentTheme.dark())]) {
    testWidgets('gallery renders on a small phone without overflow ($name)', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const DesignGalleryPage(), theme: theme));
      // The skeleton pulses forever, so pump fixed durations instead of settling.
      await tester.pump(const Duration(seconds: 1));
      // Scroll through everything so each section is laid out.
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.text('Créer un événement'), findsOneWidget);
    });
  }
}
