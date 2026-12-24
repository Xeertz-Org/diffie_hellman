// Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.

import 'dart:io';

import 'package:crypto/crypto.dart';

/// The trust anchor comes from the Dart package, never from the download.
final class VerifiedFile {
  const VerifiedFile(this.size, this.digest);

  final int size;
  final String digest;

  Future<bool> matches(File file) async =>
      await file.length() == size &&
      (await sha256.bind(file.openRead()).first).toString() == digest;

  /// Validate a private copy before replacing anything in the build cache.
  /// An explicit input is always read, even if a cached file exists.
  Future<File> resolve(
    File destination, {
    required Uri url,
    required String hint,
    Uri? local,
  }) async {
    final name = url.pathSegments.last;
    if (local == null && await destination.exists()) {
      if (await matches(destination)) return destination;
      throw StateError(
        'SHA-256 verification failed for cached $name. '
        'Remove ${destination.path} and rebuild.',
      );
    }
    final directory = await destination.parent.create(recursive: true);
    final temporary = await directory.createTemp('incoming-');
    try {
      final incoming = File.fromUri(temporary.uri.resolve(name));
      if (local == null) {
        await _download(url, incoming, hint);
      } else {
        final file = File.fromUri(local);
        if (await file.length() != size) throw _mismatch(name);
        await file.copy(incoming.path);
      }
      if (!await matches(incoming)) throw _mismatch(name);
      return await incoming.rename(destination.path);
    } finally {
      await temporary.delete(recursive: true);
    }
  }

  StateError _mismatch(String name) =>
      StateError('Size or SHA-256 verification failed for $name.');

  Future<void> _download(Uri url, File destination, String hint) async {
    final client = HttpClient()
      ..autoUncompress = false
      ..connectionTimeout = _timeout
      ..findProxy = HttpClient.findProxyFromEnvironment;
    final name = url.pathSegments.last;
    try {
      final response = await _openRelease(client, url);
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'Cannot download $name (HTTP ${response.statusCode}). $hint',
        );
      }
      if (response.contentLength != -1 && response.contentLength != size) {
        throw _mismatch(name);
      }
      final file = await destination.open(mode: FileMode.write);
      try {
        var received = 0;
        await for (final chunk in response.timeout(_timeout)) {
          received += chunk.length;
          if (received > size) throw _mismatch(name);
          await file.writeFrom(chunk);
        }
      } finally {
        await file.close();
      }
    } finally {
      client.close(force: true);
    }
  }
}

const _timeout = Duration(seconds: 60);

Future<HttpClientResponse> _openRelease(HttpClient client, Uri url) async {
  for (var redirects = 0; ; redirects++) {
    if (!url.isScheme('https') || url.host.isEmpty || url.userInfo.isNotEmpty) {
      throw const HttpException('Release downloads require HTTPS.');
    }
    final request = await client.getUrl(url).timeout(_timeout);
    request.followRedirects = false;
    final response = await request.close().timeout(_timeout);
    if (!response.isRedirect) return response;
    final location = response.headers.value(HttpHeaders.locationHeader);
    if (location == null || redirects >= request.maxRedirects) {
      throw const HttpException('Invalid release redirect.');
    }
    url = url.resolve(location);
    await response.drain<void>().timeout(_timeout);
  }
}
