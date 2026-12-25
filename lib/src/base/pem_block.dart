import 'dart:convert';
import 'dart:typed_data';

/// One PEM block with the expected delimiters and canonical Base64.
final class PemBlock {
  static const maxPemLength = 16 * 1024;
  static const _lineLength = 64;
  final String _begin;
  final String _end;

  const PemBlock(String label)
    : this.delimiters('-----BEGIN $label-----', '-----END $label-----');

  const PemBlock.delimiters(this._begin, this._end);

  String encode(Uint8List der) {
    final body = base64Encode(der);
    final lines = [
      for (var i = 0; i < body.length; i += _lineLength)
        body.substring(i, (i + _lineLength).clamp(0, body.length)),
    ];
    return '$_begin\n${lines.join('\n')}\n$_end\n';
  }

  String removeDelimiters(String pem) {
    if (pem.length > maxPemLength) {
      throw const FormatException('PEM too large');
    }
    final text = pem.trim();
    if (text.length <= _begin.length + _end.length ||
        !text.startsWith(_begin) ||
        !text.endsWith(_end)) {
      throw const FormatException('Invalid PEM delimiters');
    }
    return text
        .substring(_begin.length, text.length - _end.length)
        .replaceAll(RegExp(r'\s'), '');
  }

  Uint8List decode(String pem) {
    final body = removeDelimiters(pem);
    try {
      final der = base64Decode(body);
      if (base64Encode(der) == body) return der;
    } on FormatException {
      // Base64 exceptions may retain the entire private PEM source.
    }
    throw const FormatException('Invalid PEM encoding');
  }
}
