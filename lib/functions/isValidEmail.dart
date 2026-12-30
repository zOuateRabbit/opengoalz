/// Simple check of an email: something@domain.extension
/// (the server does the real one, by sending an email to it)
bool isValidEmail(String email) {
  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s.]+$').hasMatch(email);
}
