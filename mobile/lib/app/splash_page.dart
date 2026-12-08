import 'package:flutter/material.dart';

import '../design/design.dart';
import 'brand.dart';

/// Shown only while a saved session is being checked.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: BrandBackdrop(child: Center(child: RiseIn(child: Wordmark(size: 40)))),
    );
  }
}
