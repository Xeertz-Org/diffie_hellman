import 'package:diffie_hellman/src/groups/dh_groups.dart';
import 'package:diffie_hellman/src/spec/dh_parameter.dart';

/// Named groups for finite-field Diffie-Hellman.
///
/// Use the group selected by both parties. For new protocols, consider
/// [ffdhe3072] or a larger RFC 7919 group. Groups with the same modulus
/// size can use different primes and generators.
enum DhGroup {
  /// RFC 2409 group 1 with a 768-bit modulus.
  @Deprecated('Group 1 is below modern finite-field DH security levels.')
  g1,

  /// RFC 2409 group 2 with a 1024-bit modulus.
  @Deprecated('Group 2 is below modern finite-field DH security levels.')
  g2,

  /// RFC 3526 group 5 with a 1536-bit modulus.
  @Deprecated('Group 5 is below modern finite-field DH security levels.')
  g5,

  /// RFC 3526 group 14 with a 2048-bit modulus.
  g14,

  /// RFC 3526 group 15 with a 3072-bit modulus.
  g15,

  /// RFC 3526 group 16 with a 4096-bit modulus.
  g16,

  /// RFC 3526 group 17 with a 6144-bit modulus.
  g17,

  /// RFC 3526 group 18 with an 8192-bit modulus.
  g18,

  /// RFC 5114 group with a 1024-bit modulus and a 160-bit subgroup order.
  @Deprecated('Group 22 is below modern finite-field DH security levels.')
  g22,

  /// RFC 5114 group with a 2048-bit modulus and a 224-bit subgroup order.
  ///
  /// Retained for compatibility and discouraged for new protocols.
  g23,

  /// RFC 5114 group with a 2048-bit modulus and a 256-bit subgroup order.
  ///
  /// Retained for compatibility and discouraged for new protocols.
  g24,

  /// RFC 7919 2048-bit FFDHE group.
  ffdhe2048,

  /// RFC 7919 3072-bit FFDHE group.
  ffdhe3072,

  /// RFC 7919 4096-bit FFDHE group.
  ffdhe4096,

  /// RFC 7919 6144-bit FFDHE group.
  ffdhe6144,

  /// RFC 7919 8192-bit FFDHE group.
  ffdhe8192;

  /// The group's modulus, generator, order and default private length.
  DhParameter get parameter => getParameter(this);
}
