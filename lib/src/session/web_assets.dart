/// Trusted worker location for a browser session.
sealed class SessionWebAssets {
  /// Absolute, same-origin URL of the dedicated module worker.
  final Uri worker;

  const SessionWebAssets({required this.worker});

  static void _checkDirectory(Uri directory) {
    if (!directory.path.endsWith('/')) {
      throw ArgumentError('Expected a directory ending in /', 'directory');
    }
  }
}

/// The standalone Dart worker for finite-field Diffie-Hellman.
///
/// Serve `dh.mjs` as trusted application code. It contains the same Dart
/// engine compiled to WasmGC and JavaScript. The worker selects a supported
/// runtime before creating any key and does not load OpenSSL.
final class DhWebAssets extends SessionWebAssets {
  /// Uses the app's explicit worker URL, including any content hash.
  const DhWebAssets({required super.worker});

  /// Uses a directory containing `dh.mjs` from `diffie_hellman`.
  factory DhWebAssets.fromBase(Uri directory) {
    SessionWebAssets._checkDirectory(directory);
    return DhWebAssets(worker: directory.resolve('dh.mjs'));
  }

  /// Resolves the worker after Flutter binding initialization. Supply
  /// `assetManager.getAssetUrl` from `dart:ui_web` and the document base URI.
  factory DhWebAssets.flutter(
    String Function(String) getAssetUrl, {
    required Uri base,
  }) => DhWebAssets(
    worker: base.resolve(getAssetUrl('packages/diffie_hellman/assets/dh.mjs')),
  );
}

/// The two matching files from `diffie_hellman_native` served by the app.
///
/// Supply trusted URLs on the app's own origin. Serving the worker is
/// equivalent to serving application JavaScript. Never use a peer's URLs.
final class EcdhWebAssets extends SessionWebAssets {
  /// URL of its OpenSSL WebAssembly module.
  final Uri module;

  /// Uses explicit URLs, including any content hashes added by a build.
  const EcdhWebAssets({required super.worker, required this.module});

  /// Uses a directory containing `runtime.mjs` and `crypto.wasm`.
  factory EcdhWebAssets.fromBase(Uri directory) {
    SessionWebAssets._checkDirectory(directory);
    return EcdhWebAssets(
      worker: directory.resolve('runtime.mjs'),
      module: directory.resolve('crypto.wasm'),
    );
  }

  /// Resolves Flutter package assets once, after initializing the binding.
  ///
  /// Pass `assetManager.getAssetUrl` from `dart:ui_web` and the document's
  /// base URI. This also handles Flutter builds with content-hashed filenames.
  factory EcdhWebAssets.flutter(
    String Function(String) getAssetUrl, {
    required Uri base,
  }) {
    const path = 'packages/diffie_hellman_native/assets/';
    return EcdhWebAssets(
      worker: base.resolve(getAssetUrl('${path}runtime.mjs')),
      module: base.resolve(getAssetUrl('${path}crypto.wasm')),
    );
  }
}
