// Smoke test: the app starts and shows the JOSENT welcome screen without
// layout overflow, on a small phone and on a common phone size.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:josent/main.dart';

void main() {
  const phones = <String, Size>{
    'small phone (360x640)': Size(360, 640),
    'common phone (390x844)': Size(390, 844),
  };

  phones.forEach((name, size) {
    testWidgets('welcome screen renders on a $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const JosentApp());
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('JOSENT'), findsWidgets);
      expect(find.text('Join, Share And Enjoy Events'), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
    });
  });
}
