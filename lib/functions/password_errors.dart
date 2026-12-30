/// What is wrong with a new password, null if nothing is
String? newPasswordError(String password) {
  if (password.isEmpty) return 'Password is required';
  if (password.length < 6) return 'Password must be at least 6 characters';
  return null;
}

/// What is wrong with the second entry of a new password, null if nothing is
String? confirmPasswordError(String password, String confirmPassword) {
  if (confirmPassword.isEmpty) return 'Confirm Password is required';
  if (confirmPassword != password) return 'Passwords do not match';
  return null;
}
