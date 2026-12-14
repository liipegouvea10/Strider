import 'dart:async';
import 'package:flutter_test/flutter_test.dart';

// Layout tests use the platform's real Reduce Motion setting so perpetual
// cosmetic animations do not keep pumpAndSettle running. Motion tests opt in.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  binding.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  await testMain();
}
