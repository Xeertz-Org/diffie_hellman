/// Formats for the group parameters embedded in standard PEM keys.
enum DhKeyEncoding {
  /// PKCS#3 parameters, the default for public and private keys.
  ///
  /// Carries the modulus `p`, generator `g` and optional private length `l`.
  /// The reader recovers the subgroup order for named groups. Use [x942]
  /// when exporting a custom subgroup order.
  pkcs3,

  /// X9.42 parameters with an explicit subgroup order.
  ///
  /// Carries `p`, `g` and the required order `q`. The private generation
  /// length `l` is omitted.
  x942,
}
