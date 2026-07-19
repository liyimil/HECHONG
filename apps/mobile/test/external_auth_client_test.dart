import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/features/auth/data/external_auth_client.dart';

void main() {
  test('Apple nonce uses the SHA-256 value verified by the API', () {
    expect(
      digestAppleNonce('abc'),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });
}
