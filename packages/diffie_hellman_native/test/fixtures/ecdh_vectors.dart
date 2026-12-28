import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

Uint8List hex(String input) => Uint8List.fromList([
  for (var i = 0; i < input.length; i += 2)
    int.parse(input.substring(i, i + 2), radix: 16),
]);

// Public examples in RFC 7748 §§6.1–6.2 and RFC 8291 Appendix A.
// OpenSSL kdf computed the package-specific HKDF outputs independently
// from each published shared secret, not from either implementation here.
const vectors = [
  (
    curve: EcdhCurve.x25519,
    secret: '4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742',
    alice:
        '77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba5'
        '1db92c2a',
    alicePublic:
        '8520f0098930a754748b7ddcb43ef75a0dbf3a0d26381af4eba4a98e'
        'aa9b4e6a',
    bob:
        '5dab087e624a8a4b79e17f8b83800ee66f3bb1292618b6fd1c2f8b27'
        'ff88e0eb',
    bobPublic:
        'de9edb7d7b7dc1b4d35b61c2ece435373f8343c85b78674dadfc7e14'
        '6f882b4f',
    forward:
        'f98b535d68096b55d4f59f4b6779aa09fd68ad14b915a9bce318ead1'
        '47c988025a02e321bf99b0fb0b46',
    backward:
        '9b4f9a9abf5e05121568dd21a93939a05a8c31834217b81556ff1605'
        '79036eccf5a2e57e19840a4c0a9f',
    empty:
        'bd3b2e791d516450c76c0c8c3247af50382863b010b5270c9dba5b73'
        '8ce39bb4',
    lastBlock:
        '8620f0b131a1e9cde6c1729e709ddfd0f3cdd9e403dcb4dd64f24905'
        'f8169acc',
  ),
  (
    curve: EcdhCurve.x448,
    secret:
        '07fff4181ac6cc95ec1c16a94a0f74d12da232ce40a77552281d282b'
        'b60c0b56fd2464c335543936521c24403085d59a449a5037514a879d',
    alice:
        '9a8f4925d1519f5775cf46b04b5800d4ee9ee8bae8bc5565d498c28d'
        'd9c9baf574a9419744897391006382a6f127ab1d9ac2d8c0a598726b',
    alicePublic:
        '9b08f7cc31b7e3e67d22d5aea121074a273bd2b83de09c63faa73d2c'
        '22c5d9bbc836647241d953d40c5b12da88120d53177f80e532c41fa0',
    bob:
        '1c306a7ac2a0e2e0990b294470cba339e6453772b075811d8fad0d1d'
        '6927c120bb5ee8972b0d3e21374c9c921b09d1b0366f10b65173992d',
    bobPublic:
        '3eb7a829b0cd20f5bcfc0b599b6feccf6da4627107bdb0d4f345b430'
        '27d8b972fc3e34fb4232a13ca706dcb57aec3dae07bdc1c67bf33609',
    forward:
        'ccf7cc3f1705ea14b82d6007ba546bd0d0a0efbb59ebfd2f9df19cd6'
        '194e4d9ae069a757068f5060079e',
    backward:
        '55f45b61670aba033d329f8722cabd6b5319526d671fe110eee2d289'
        '9cb167486c0b6b432248a5dd93e1',
    empty:
        '9ee114fafd6f3412e824f6999d9c0c062a7ae1ff891b602f3c528b29'
        '5478590d',
    lastBlock:
        '480c09c0de294c6c2d758c3a092d1c04722923e3be4edf4ed743c88a'
        '84441bf5',
  ),
  (
    curve: EcdhCurve.p256,
    secret: '932acbd63208387133837b0cd995911c3441eb66000998614a592727aef6912b',
    alice: 'c9f58f89813e9f8e872e71f42aa64e1757c9254dcc62b72ddc010bb4043ea11c',
    alicePublic:
        '04fe33f4ab0dea71914db55823f73b54948f41306d920732dbb9a59a5328648220'
        '0e597a7b7bc260ba1c227998580992e93973002f3012a28ae8f06bbb78e5ec0f',
    bob: 'ab5757a70dd4a53e553a6bbf71ffefea2874ec07a6b379e3c48f895a02dc33de',
    bobPublic:
        '042571b2becdfde360551aaf1ed0f4cd366c11cebe555f89bcb7b186a533391731'
        '68ece2ebe018597bd30479b86e3c8f8eced577ca59187e9246990db682008b0e',
    forward:
        'd874c7e14d2bb6f1049dd3a5ae27ba553af6af9c011459ce9811143d'
        '0cf4c8c40250000bb68532528d73',
    backward:
        '9aa5b936c6c3bddd4b22773b9b38c68b17185d74ea44822821ebdadb'
        '584d9e91e321d1bcff1f510bf61e',
    empty: '8eff57871db2564a27851424b8bb68d23740d8d983dede62fc3ccea29e569c69',
    lastBlock:
        'ca6ca69d7c38ad8fd06f089209d76422c95b400d2aba5e2489c9dad2654cc0e6',
  ),
];
