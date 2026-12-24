import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/widgets.dart';

import 'probe.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final results = await run();
    debugPrintSynchronously('DH_CHECK PASS $results');
  } catch (error) {
    debugPrintSynchronously('DH_CHECK ERROR ${error.runtimeType}');
    rethrow;
  }
}
