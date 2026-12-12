import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// Pure-Dart SHA-256, HMAC-SHA256, PBKDF2, and Authenticated Encrypted Backup
/// codec (`BAYAN_ENC_V1`) with zero external dependencies.
class BackupCrypto {
  static const String magicPrefix = 'BAYAN_ENC_V1:';

  static bool isEncrypted(String payload) => payload.trim().startsWith(magicPrefix);

  static const List<int> _k = [
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
  ];

  static int _rotr(int x, int n) =>
      ((x & 0xffffffff) >>> n) | ((x << (32 - n)) & 0xffffffff);

  static Uint8List sha256(List<int> input) {
    final len = input.length;
    final bitLen = len * 8;
    final padLen = ((len + 9 + 63) ~/ 64) * 64;
    final buf = Uint8List(padLen);
    buf.setRange(0, len, input);
    buf[len] = 0x80;
    for (int i = 0; i < 8; i++) {
      buf[padLen - 1 - i] = (bitLen >>> (i * 8)) & 0xff;
    }

    var h0 = 0x6a09e667;
    var h1 = 0xbb67ae85;
    var h2 = 0x3c6ef372;
    var h3 = 0xa54ff53a;
    var h4 = 0x510e527f;
    var h5 = 0x9b05688c;
    var h6 = 0x1f83d9ab;
    var h7 = 0x5be0cd19;

    final w = List<int>.filled(64, 0);
    for (int offset = 0; offset < padLen; offset += 64) {
      for (int i = 0; i < 16; i++) {
        final j = offset + i * 4;
        w[i] = (buf[j] << 24) |
            (buf[j + 1] << 16) |
            (buf[j + 2] << 8) |
            buf[j + 3];
      }
      for (int i = 16; i < 64; i++) {
        final s0 = _rotr(w[i - 15], 7) ^
            _rotr(w[i - 15], 18) ^
            ((w[i - 15] & 0xffffffff) >>> 3);
        final s1 = _rotr(w[i - 2], 17) ^
            _rotr(w[i - 2], 19) ^
            ((w[i - 2] & 0xffffffff) >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }
      var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
      for (int i = 0; i < 64; i++) {
        final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final ch = (e & f) ^ ((~e) & g);
        final temp1 = (h + s1 + ch + _k[i] + w[i]) & 0xffffffff;
        final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xffffffff;
        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }
      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
      h5 = (h5 + f) & 0xffffffff;
      h6 = (h6 + g) & 0xffffffff;
      h7 = (h7 + h) & 0xffffffff;
    }

    final out = Uint8List(32);
    for (int i = 0; i < 8; i++) {
      final hv = [h0, h1, h2, h3, h4, h5, h6, h7][i];
      out[i * 4] = (hv >>> 24) & 0xff;
      out[i * 4 + 1] = (hv >>> 16) & 0xff;
      out[i * 4 + 2] = (hv >>> 8) & 0xff;
      out[i * 4 + 3] = hv & 0xff;
    }
    return out;
  }

  static Uint8List hmacSha256(List<int> key, List<int> data) {
    final k = key.length > 64 ? sha256(key) : Uint8List.fromList(key);
    final paddedKey = Uint8List(64)..setRange(0, k.length, k);
    final ipad = Uint8List(64);
    final opad = Uint8List(64);
    for (int i = 0; i < 64; i++) {
      ipad[i] = paddedKey[i] ^ 0x36;
      opad[i] = paddedKey[i] ^ 0x5c;
    }
    final inner = sha256([...ipad, ...data]);
    return sha256([...opad, ...inner]);
  }

  static Uint8List deriveKey(String password, Uint8List salt,
      {int iterations = 10000}) {
    var u = hmacSha256(utf8.encode(password), [...salt, 0, 0, 0, 1]);
    final out = Uint8List.fromList(u);
    for (int i = 1; i < iterations; i++) {
      u = hmacSha256(utf8.encode(password), u);
      for (int j = 0; j < 32; j++) {
        out[j] ^= u[j];
      }
    }
    return out;
  }

  static Uint8List _keystream(Uint8List encKey, Uint8List iv, int length) {
    final out = Uint8List(length);
    int offset = 0;
    int counter = 0;
    while (offset < length) {
      final block = sha256([
        ...encKey,
        ...iv,
        (counter >>> 24) & 0xff,
        (counter >>> 16) & 0xff,
        (counter >>> 8) & 0xff,
        counter & 0xff,
      ]);
      final take = (length - offset) < 32 ? (length - offset) : 32;
      out.setRange(offset, offset + take, block);
      offset += take;
      counter++;
    }
    return out;
  }

  static String encryptBackup(String plainJson, String password) {
    if (password.isEmpty) {
      throw ArgumentError('Encryption password cannot be empty');
    }
    final rnd = Random.secure();
    final salt =
        Uint8List.fromList(List<int>.generate(16, (_) => rnd.nextInt(256)));
    final iv =
        Uint8List.fromList(List<int>.generate(16, (_) => rnd.nextInt(256)));
    final masterKey = deriveKey(password, salt);
    final encKey = sha256([...masterKey, 1]);
    final macKey = sha256([...masterKey, 2]);

    final plainBytes = utf8.encode(plainJson);
    final stream = _keystream(encKey, iv, plainBytes.length);
    final cipher = Uint8List(plainBytes.length);
    for (int i = 0; i < plainBytes.length; i++) {
      cipher[i] = plainBytes[i] ^ stream[i];
    }
    final tag = hmacSha256(macKey, [...salt, ...iv, ...cipher]);

    return '$magicPrefix${base64Encode(salt)}:${base64Encode(iv)}:${base64Encode(cipher)}:${base64Encode(tag)}';
  }

  static String decryptBackup(String payload, String password) {
    if (!payload.startsWith(magicPrefix)) {
      throw const FormatException('Invalid encrypted backup header');
    }
    final parts = payload.substring(magicPrefix.length).split(':');
    if (parts.length != 4) {
      throw const FormatException('Corrupted encrypted backup structure');
    }
    final salt = base64Decode(parts[0]);
    final iv = base64Decode(parts[1]);
    final cipher = base64Decode(parts[2]);
    final tag = base64Decode(parts[3]);
    if (salt.length != 16 || iv.length != 16 || tag.length != 32) {
      throw const FormatException('Invalid encrypted backup parameters');
    }

    final masterKey = deriveKey(password, salt);
    final encKey = sha256([...masterKey, 1]);
    final macKey = sha256([...masterKey, 2]);
    final expectedTag = hmacSha256(macKey, [...salt, ...iv, ...cipher]);

    var diff = tag.length ^ expectedTag.length;
    for (int i = 0; i < tag.length && i < expectedTag.length; i++) {
      diff |= tag[i] ^ expectedTag[i];
    }
    if (diff != 0) {
      throw const FormatException('Wrong password or corrupted backup');
    }

    final stream = _keystream(encKey, iv, cipher.length);
    final plain = Uint8List(cipher.length);
    for (int i = 0; i < cipher.length; i++) {
      plain[i] = cipher[i] ^ stream[i];
    }
    return utf8.decode(plain);
  }

  static String generateRandomKeyHex([int bytes = 32]) {
    final rnd = Random.secure();
    final buf = List<int>.generate(bytes, (_) => rnd.nextInt(256));
    return buf.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static String hashPin(String pin) {
    final rnd = Random.secure();
    final salt =
        Uint8List.fromList(List<int>.generate(16, (_) => rnd.nextInt(256)));
    final digest = deriveKey(pin, salt, iterations: 2000);
    return 'PIN_V1:${base64Encode(salt)}:${base64Encode(digest)}';
  }

  static bool verifyPin(String pin, String stored) {
    if (stored.isEmpty) return false;
    if (!stored.startsWith('PIN_V1:')) {
      // Legacy plaintext fallback (constant-length check)
      final a = utf8.encode(pin);
      final b = utf8.encode(stored);
      var diff = a.length ^ b.length;
      for (int i = 0; i < a.length && i < b.length; i++) {
        diff |= a[i] ^ b[i];
      }
      return diff == 0;
    }
    final parts = stored.split(':');
    if (parts.length != 3) return false;
    try {
      final salt = base64Decode(parts[1]);
      final expected = base64Decode(parts[2]);
      final actual = deriveKey(pin, salt, iterations: 2000);
      var diff = actual.length ^ expected.length;
      for (int i = 0; i < actual.length && i < expected.length; i++) {
        diff |= actual[i] ^ expected[i];
      }
      return diff == 0;
    } catch (_) {
      return false;
    }
  }
}

class CompanyProfile {
  final String id;
  final String name;
  final String taxId;
  final String currency;
  final String dbFileName;

  const CompanyProfile({
    required this.id,
    required this.name,
    this.taxId = '',
    this.currency = 'SAR',
    required this.dbFileName,
  });

  factory CompanyProfile.fromMap(Map<String, dynamic> m) => CompanyProfile(
        id: (m['id'] ?? 'default').toString(),
        name: (m['name'] ?? 'Default Company').toString(),
        taxId: (m['tax_id'] ?? '').toString(),
        currency: (m['currency'] ?? 'SAR').toString(),
        dbFileName: (m['db_file'] ?? 'bayan_pro.sqlite').toString(),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'tax_id': taxId,
        'currency': currency,
        'db_file': dbFileName,
      };
}
