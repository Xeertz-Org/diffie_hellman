// Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.

import 'package:hooks/hooks.dart';

enum Distribution { source, fetch, local }

const defaultDistribution = Distribution.fetch;
const _prefix = 'hooks.user_defines.diffie_hellman_native';

final class BuildOptions {
  const BuildOptions._(this.mode, this.path, this.mirror);

  final Distribution mode;
  final Uri? path;
  final Uri? mirror;

  static bool isEnabled(HookInputUserDefines defines) {
    if (defines['features'] != null) {
      throw ArgumentError(
        '$_prefix.features is no longer supported. Replace features: [] '
        'with enabled: false or remove features: [ecdh] to use the default.',
      );
    }
    return switch (defines['enabled']) {
      null => true,
      bool enabled => enabled,
      _ => throw ArgumentError('$_prefix.enabled must be true or false.'),
    };
  }

  factory BuildOptions.parse(
    HookInputUserDefines defines, {
    required bool acceptsPrebuilt,
  }) {
    final mode = switch (defines['build_mode']) {
      null when !acceptsPrebuilt || defines['openssl_archive'] != null =>
        Distribution.source,
      null when defines['release_base_url'] != null => Distribution.fetch,
      null => defaultDistribution,
      final name => Distribution.values.asNameMap()[name],
    };
    if (mode == null) {
      throw ArgumentError(
        '$_prefix.build_mode must be source, fetch or local.',
      );
    }
    for (final (option, requiredMode) in [
      ('openssl_archive', Distribution.source),
      ('local_path', Distribution.local),
      ('release_base_url', Distribution.fetch),
    ]) {
      if (defines[option] != null && mode != requiredMode) {
        throw ArgumentError(
          '$_prefix.$option requires build_mode: ${requiredMode.name}.',
        );
      }
    }
    if (mode != Distribution.source && !acceptsPrebuilt) {
      throw ArgumentError(
        'No compatible prebuilt library for this configuration. '
        'Set $_prefix.build_mode to source.',
      );
    }
    final path = switch (mode) {
      Distribution.source when defines['openssl_archive'] != null => _path(
        defines,
        'openssl_archive',
      ),
      Distribution.local => _path(defines, 'local_path'),
      _ => null,
    };
    return BuildOptions._(mode, path, _mirror(defines['release_base_url']));
  }
}

Uri _path(HookInputUserDefines defines, String key) {
  final value = defines[key];
  if (value is String && value.trim().isNotEmpty) {
    final uri = defines.path(key)!;
    if (uri.isScheme('file') && !uri.hasQuery && !uri.hasFragment) return uri;
  }
  throw ArgumentError('$_prefix.$key must be a non-empty local path.');
}

Uri? _mirror(Object? value) {
  if (value == null) return null;
  final url = value is String ? Uri.tryParse(value) : null;
  if (url == null ||
      !url.isScheme('https') ||
      url.host.isEmpty ||
      url.userInfo.isNotEmpty ||
      url.hasQuery ||
      url.hasFragment) {
    throw ArgumentError(
      '$_prefix.release_base_url must be an HTTPS directory.',
    );
  }
  return url.path.endsWith('/') ? url : url.replace(path: '${url.path}/');
}
