import 'package:bayan_core/bayan_core.dart';
import 'package:test/test.dart';

void main() {
  test(
      'BackupCrypto encrypts, decrypts, and rejects wrong password or tampering',
      () {
    const sample = '{"company":"Bayan Pro","entries":[{"id":1,"amt":500}]}';
    final encrypted = BackupCrypto.encryptBackup(sample, 'SecretPass#2026');
    expect(encrypted.startsWith(BackupCrypto.magicPrefix), isTrue);
    expect(encrypted.contains('Bayan Pro'), isFalse);

    final decrypted = BackupCrypto.decryptBackup(encrypted, 'SecretPass#2026');
    expect(decrypted, sample);

    expect(
      () => BackupCrypto.decryptBackup(encrypted, 'WrongPass'),
      throwsFormatException,
    );

    final tampered = '${encrypted.substring(0, encrypted.length - 2)}AA';
    expect(
      () => BackupCrypto.decryptBackup(tampered, 'SecretPass#2026'),
      throwsFormatException,
    );
  });

  test('hashPin & verifyPin use salted PBKDF2 and reject wrong PINs', () {
    final h1 = BackupCrypto.hashPin('4829');
    final h2 = BackupCrypto.hashPin('4829');
    expect(h1.startsWith('PIN_V1:'), isTrue);
    expect(h1, isNot(equals(h2))); // distinct random salts
    expect(BackupCrypto.verifyPin('4829', h1), isTrue);
    expect(BackupCrypto.verifyPin('0000', h1), isFalse);
    expect(BackupCrypto.generateRandomKeyHex(32).length, 64);
  });
}
