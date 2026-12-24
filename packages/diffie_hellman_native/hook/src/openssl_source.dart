import 'dart:io';

import 'verified_file.dart';

const opensslRelease = 'openssl-4.1.1';
const opensslArchive = '$opensslRelease.tar.gz';
const _url =
    'https://github.com/openssl/openssl/releases/download/'
    '$opensslRelease/$opensslArchive';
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
