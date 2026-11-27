import 'package:integration_test/integration_test.dart';

import '../test/technical_teaching_native_test.dart' as review;

/// Native-host entry point for the same opt-in, real-account qualification.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  review.main(nativeHost: true);
}
