import 'dart:typed_data';

/// Two application keys derived from one authenticated exchange.
///
/// A peer's [send] matches the other peer's [receive] when both use the same
/// salt and length, exchanging the two direction labels. Clear the mutable
/// bytes when the application no longer needs them.
abstract interface class DirectionalKeys {
  /// Key for messages sent by the local peer.
  Uint8List get send;

  /// Key for messages received by the local peer.
  Uint8List get receive;
}
