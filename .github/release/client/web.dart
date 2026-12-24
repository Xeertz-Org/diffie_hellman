import 'dart:convert';
import 'dart:js_interop';

import 'package:diffie_hellman/diffie_hellman.dart';

import 'probe.dart';

@JS('finished')
external void finished(JSString result);
Future<void> main() async {
  try {
    final assets = DhWebAssets.fromBase(Uri.base.resolve('dh/'));
    final curves = EcdhWebAssets.fromBase(Uri.base.resolve('crypto/'));
    finished(jsonEncode(await run(dh: assets, ec: curves)).toJS);
  } catch (e) {
    finished(jsonEncode({'failed': e.runtimeType.toString()}).toJS);
  }
}
