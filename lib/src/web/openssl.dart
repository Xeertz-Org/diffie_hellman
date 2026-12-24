import 'dart:js_interop';

/// Emscripten's wasm32 interface to the same libcrypto functions as the native
/// engine. All addresses are offsets into the module's current linear memory.
extension type OpenSsl(JSObject _) implements JSObject {
  @JS('HEAPU8')
  external JSUint8Array get heap;

  @JS('_malloc')
  external int allocate(int length);
  @JS('_free')
  external void free(int address);
  @JS('_OPENSSL_cleanse')
  external void cleanse(int address, int length);
  @JS('_CRYPTO_memcmp')
  external int compare(int left, int right, int length);
  @JS('_ERR_clear_error')
  external void clearError();

  // C layout and constants from the headers used to build the module.
  @JS('_dh_param_size')
  external int parameterSize();
  @JS('_dh_extract_only')
  external int extractOnly();
  @JS('_dh_expand_only')
  external int expandOnly();
  @JS('_dh_hmac_sha256')
  external int hmacSha256();
  @JS('_dh_openssl_version')
  external int headerVersion();
  @JS('_OpenSSL_version_num')
  external int version();

  @JS('_EVP_KEYMGMT_fetch')
  external int fetchKeyManagement(int context, int name, int properties);
  @JS('_EVP_KEYMGMT_free')
  external void freeKeyManagement(int algorithm);
  @JS('_EVP_KEYEXCH_fetch')
  external int fetchExchange(int context, int name, int properties);
  @JS('_EVP_KEYEXCH_free')
  external void freeExchange(int algorithm);

  @JS('_EVP_PKEY_CTX_new_from_name')
  external int newKeyContext(int context, int name, int properties);
  @JS('_EVP_PKEY_CTX_new_from_pkey')
  external int newAgreementContext(int context, int key, int properties);
  @JS('_EVP_PKEY_CTX_free')
  external void freeKeyContext(int context);
  @JS('_EVP_PKEY_keygen_init')
  external int initGeneration(int context);
  @JS('_EVP_PKEY_generate')
  external int generate(int context, int key);
  @JS('_EVP_PKEY_new_raw_private_key_ex')
  external int importPrivate(
    int context,
    int name,
    int properties,
    int bytes,
    int length,
  );
  @JS('_EVP_PKEY_new_raw_public_key_ex')
  external int importPublic(
    int context,
    int name,
    int properties,
    int bytes,
    int length,
  );
  @JS('_EVP_PKEY_get_raw_public_key')
  external int getPublicKey(int key, int bytes, int length);
  @JS('_EVP_PKEY_is_a')
  external int isKeyType(int key, int name);
  @JS('_EVP_PKEY_free')
  external void freeKey(int key);

  @JS('_EVP_PKEY_derive_init')
  external int initAgreement(int context);
  @JS('_EVP_PKEY_derive_set_peer')
  external int setPeer(int context, int peer);
  @JS('_EVP_PKEY_derive')
  external int agree(int context, int bytes, int length);

  @JS('_EVP_KDF_fetch')
  external int fetchKdf(int context, int name, int properties);
  @JS('_EVP_KDF_free')
  external void freeKdf(int algorithm);
  @JS('_EVP_KDF_CTX_new')
  external int newKdfContext(int algorithm);
  @JS('_EVP_KDF_CTX_free')
  external void freeKdfContext(int context);
  @JS('_EVP_KDF_derive')
  external int derive(int context, int output, int length, int parameters);

  // The wasm32 ABI puts the address for a struct return value first.
  @JS('_OSSL_PARAM_construct_end')
  external void end(int result);
  @JS('_OSSL_PARAM_construct_octet_string')
  external void octets(int result, int name, int bytes, int length);
  @JS('_OSSL_PARAM_construct_int')
  external void integer(int result, int name, int value);

  @JS('_EVP_aes_256_cbc')
  external int aes256Cbc();
  @JS('_EVP_PKEY2PKCS8')
  external int encodePrivate(int key);
  @JS('_EVP_PKCS82PKEY')
  external int decodePrivate(int plain);
  @JS('_PKCS8_PRIV_KEY_INFO_free')
  external void freePlain(int plain);
  @JS('_PKCS8_encrypt')
  external int encrypt(
    int algorithm,
    int cipher,
    int password,
    int length,
    int salt,
    int saltLength,
    int iterations,
    int plain,
  );
  @JS('_PKCS8_decrypt')
  external int decrypt(int encrypted, int password, int length);
  @JS('_X509_SIG_free')
  external void freeEncrypted(int encrypted);
  @JS('_i2d_X509_SIG')
  external int encodeEncrypted(int encrypted, int cursor);
  @JS('_d2i_X509_SIG')
  external int decodeEncrypted(int encrypted, int cursor, int length);
}
