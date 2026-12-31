import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/functions/isValidEmail.dart';
import 'package:opengoalz/functions/password_errors.dart';
import 'package:opengoalz/pages/login_page.dart';
import 'package:opengoalz/widgets/form_widgets.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, required this.isRegistering});

  static Route<void> route({bool isRegistering = false}) {
    return MaterialPageRoute(
      builder: (context) => RegisterPage(isRegistering: isRegistering),
    );
  }

  final bool isRegistering;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  static final _forbiddenChars =
      RegExp(r'[!@#$%^&*()+=\-`~\[\]{}|\\;:",<.>/?]');

  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLoading = false;
  bool _isPasswordHidden = true;

  /// Waits for the end of the typing before asking the server
  Timer? _usernameTimer;

  /// The last username that the server knows
  String? _takenUsername;

  @override
  void initState() {
    super.initState();
    for (final controller in [
      _emailController,
      _passwordController,
      _confirmPasswordController,
    ]) {
      controller.addListener(_refresh);
    }
    _usernameController.addListener(_onUsernameChanged);
  }

  @override
  void dispose() {
    _usernameTimer?.cancel();
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  void _onUsernameChanged() {
    _refresh();
    _usernameTimer?.cancel();
    _usernameTimer = Timer(const Duration(milliseconds: 400), () async {
      try {
        await _checkUsernameIsFree();
      } catch (error) {
        // Checked again when the form is sent
        debugPrint('Username not checked: $error');
      }
    });
  }

  String? get _emailError => isValidEmail(_emailController.text.trim())
      ? null
      : 'Please enter a valid email address';

  String? get _usernameError {
    final username = _usernameController.text.trim();
    if (username.isEmpty) return 'Username is required';
    if (username.length < 3) return 'Username must be at least 3 characters';
    if (username.length > 24) return 'Username cannot exceed 24 characters';
    final forbidden = _forbiddenChars.stringMatch(username);
    if (forbidden != null) return '[$forbidden] is invalid in usernames';
    if (username == _takenUsername) return 'Username already exists';
    return null;
  }

  String? get _passwordError => newPasswordError(_passwordController.text);

  String? get _confirmPasswordError => confirmPasswordError(
      _passwordController.text, _confirmPasswordController.text);

  String? get _firstError =>
      _emailError ?? _usernameError ?? _passwordError ?? _confirmPasswordError;

  /// Asks the server if the username is taken, whatever the capitals
  Future<void> _checkUsernameIsFree() async {
    if (_usernameError != null) return;
    final username = _usernameController.text.trim();
    final existing = await supabase
        .from('profiles')
        .select('username')
        .ilike('username', username.replaceAll('_', r'\_'))
        .limit(1);
    if (!mounted || existing.isEmpty) return;
    setState(() => _takenUsername = username);
  }

  Future<void> _signUp() async {
    if (_isLoading) return;
    if (_firstError != null) {
      context.showSnackBarError(_firstError!);
      return;
    }
    setState(() => _isLoading = true);
    try {
      await _createAccount();
    } on AuthRetryableFetchException catch (error) {
      if (!mounted) return;
      context.showSnackBarError(error.message
              .contains('Error sending confirmation email')
          ? 'The confirmation email could not be sent. Please check the address or try again later.'
          : 'Unable to connect to the server. Check your internet connection.');
    } on AuthException catch (error) {
      if (!mounted) return;
      context.showSnackBarError(error.message
              .contains('Error sending confirmation email')
          ? 'The confirmation email could not be sent. Please check the address or try again later.'
          : error.message);
    } catch (error) {
      if (!mounted) return;
      context.showSnackBarError('Unable to create the account: $error');
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _createAccount() async {
    await _checkUsernameIsFree();
    if (!mounted) return;
    if (_usernameError != null) {
      context.showSnackBarError(_usernameError!);
      return;
    }

    final email = _emailController.text.trim();
    final response = await supabase.auth.signUp(
      email: email,
      password: _passwordController.text,
      data: {'username': _usernameController.text.trim()},
    );
    if (!mounted) return;

    // No identity: the server does not create a second account for an email
    if (response.user?.identities?.isEmpty ?? false) {
      context.showSnackBarError('This email already has an account');
      return;
    }
    TextInput.finishAutofillContext();
    await context.showInfoDialog(
        'Please check your email to verify your account and start playing!');
    if (!mounted) return;
    Navigator.of(context)
        .pushAndRemoveUntil(LoginPage.route(email: email), (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final showPassword = ShowPasswordButton(
      isHidden: _isPasswordHidden,
      onPressed: () => setState(() => _isPasswordHidden = !_isPasswordHidden),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Create your account')),
      body: MaxWidthContainer(
        child: AutofillGroup(
          child: ListView(
            padding: formPadding,
            children: [
              _field(
                _emailController,
                label: 'Email',
                icon: Icons.email,
                error: _emailError,
                keyboardType: TextInputType.emailAddress,
                autofillHint: AutofillHints.email,
              ),
              formSpacer6,
              _field(
                _usernameController,
                label: 'Username',
                icon: iconUser,
                error: _usernameError,
                autofillHint: AutofillHints.newUsername,
              ),
              formSpacer6,
              _field(
                _passwordController,
                label: 'Password',
                icon: Icons.lock,
                error: _passwordError,
                isHidden: _isPasswordHidden,
                suffix: showPassword,
                autofillHint: AutofillHints.newPassword,
              ),
              formSpacer6,
              _field(
                _confirmPasswordController,
                label: 'Confirm the password',
                icon: Icons.lock,
                error: _confirmPasswordError,
                isHidden: _isPasswordHidden,
                autofillHint: AutofillHints.newPassword,
                onSubmitted: _signUp,
              ),
              formSpacer12,
              LoadingButton(
                icon: Icons.person_add,
                text: 'Register',
                isLoading: _isLoading,
                onPressed: _firstError == null ? _signUp : null,
              ),
              formSpacer6,
              TextButton(
                onPressed: () => Navigator.of(context).canPop()
                    ? Navigator.of(context).pop()
                    : Navigator.of(context).pushReplacement(LoginPage.route()),
                child: Text('I already have an account',
                    style: TextStyle(fontSize: fontSizeSmall)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The error is only shown once something is typed
  Widget _field(
    TextEditingController controller, {
    required String label,
    required IconData icon,
    required String? error,
    required String autofillHint,
    TextInputType? keyboardType,
    bool isHidden = false,
    Widget? suffix,
    VoidCallback? onSubmitted,
  }) {
    final isEmpty = controller.text.isEmpty;
    return TextField(
      controller: controller,
      obscureText: isHidden,
      autocorrect: false,
      keyboardType: keyboardType,
      textInputAction:
          onSubmitted == null ? TextInputAction.next : TextInputAction.done,
      autofillHints: [autofillHint],
      onSubmitted: onSubmitted == null ? null : (_) => onSubmitted(),
      style: TextStyle(fontSize: fontSizeMedium),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontSize: fontSizeMedium),
        prefixIcon: Icon(icon,
            size: iconSizeSmall,
            color: isEmpty
                ? null
                : error == null
                    ? Colors.green
                    : Theme.of(context).colorScheme.error),
        suffixIcon: suffix,
        errorText: isEmpty ? null : error,
        errorStyle: TextStyle(fontSize: fontSizeSmall),
      ),
    );
  }
}
