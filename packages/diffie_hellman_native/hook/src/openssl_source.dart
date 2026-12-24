import 'dart:io';

import 'verified_file.dart';

const opensslVersion = '4.1.1';
const opensslRelease = 'openssl-$opensslVersion';
const opensslArchive = '$opensslRelease.tar.gz';
const opensslReleases = 'https://github.com/openssl/openssl/releases';
const _url = '$opensslReleases/download/$opensslRelease/$opensslArchive';
const opensslDigest =
    'cb6a1080edd2f71fd0cf785d57df479fe67998aa166151f407cb50e50db8fc62';
const opensslArchiveSize = 55863916;

Future<File> opensslSource(Directory cache, {Uri? localArchive}) =>
    const VerifiedFile(opensslArchiveSize, opensslDigest).resolve(
      File.fromUri(cache.uri.resolve(opensslArchive)),
      url: Uri.parse(_url),
      hint: 'Use openssl_archive to provide a local copy.',
      local: localArchive,
    );
