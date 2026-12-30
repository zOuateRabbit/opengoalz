import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/functions/isValidEmail.dart';

void main() {
  test('isValidEmail accepts the usual emails', () {
    for (String email in [
      'user@example.com',
      'first.last+tag@example.com',
      'user@my-domain.com', // Hyphen in the domain
      'user@mail.example.co.uk',
    ]) {
      expect(isValidEmail(email), true, reason: email);
    }
  });

  test('isValidEmail refuses usernames and incomplete emails', () {
    for (String email in [
      '',
      'username',
      'user@',
      'user@example',
      'user@example.',
      '@example.com',
      'user name@example.com',
      'a@b@example.com',
    ]) {
      expect(isValidEmail(email), false, reason: email);
    }
  });
}
