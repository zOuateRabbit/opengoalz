import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/functions/isValidEmail.dart';
import 'package:opengoalz/functions/password_errors.dart';
import 'package:opengoalz/pages/register_page.dart';
import 'package:opengoalz/pages/splash_page.dart';
import 'package:opengoalz/widgets/form_widgets.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Forgotten password, in two steps:
/// 1. the user gives their email, and receives a code
/// 2. they type the code and choose a new password
class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key, this.email = '', this.auth, this.onDone});

  static Route<void> route({String email = ''}) {
    return MaterialPageRoute(
        builder: (context) => ResetPasswordPage(email: email));
  }

  final String email;

  /// Only given by the tests, which have no server
  final GoTrueClient? auth;
  final VoidCallback? onDone;

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  late final GoTrueClient _auth = widget.auth ?? supabase.auth;
  late final _emailController = TextEditingController(text: widget.email);
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLoading = false;
  bool _isPasswordHidden = true;

  /// The email the code was sent to, null in step 1
  String? _sentTo;

  /// A code only works once: when it was right but the new password was
  /// refused, the user can try another password without a new code
  bool _isCodeAccepted = false;
  bool _isDone = false;

  @override
  void dispose() {
    // The code logged the user in: leaving without a new password undoes it
    if (_isCodeAccepted && !_isDone) {
      _auth.signOut().ignore();
    }
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  /// Runs a request to the server, with the progress bar and the errors
  Future<void> _run(Future<void> Function() request) async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      await request();
    } on AuthException catch (error) {
      if (mounted) context.showSnackBarError(_messageOf(error));
    } catch (error) {
      if (mounted) {
        context.showSnackBarError('Unable to connect to the server: $error');
      }
    }
    if (mounted) setState(() => _isLoading = false);
  }

  String _messageOf(AuthException error) {
    if (error.code == 'otp_expired') {
      return 'This code is wrong or too old';
    }
    if (error.code == 'over_request_rate_limit') {
      return 'Too many tries, please wait a few minutes';
    }
    return error.message;
  }

  Future<void> _sendCode() async {
    final email = _emailController.text.trim();
    if (!isValidEmail(email)) {
      context.showSnackBarError('Please enter a valid email address');
      return;
    }
    await _run(() async {
      try {
        await _auth.resetPasswordForEmail(email);
      } on AuthException catch (error) {
        // Only an email with an account gets this error (one code per minute):
        // showing it would tell who has an account
        if (error.code != 'over_email_send_rate_limit') rethrow;
      }
      if (!mounted) return;
      setState(() => _sentTo = email);
      context.showSnackBar(
          'Check your emails: a code is on its way if this address has an account',
          icon: const Icon(Icons.mark_email_unread, color: Colors.green));
    });
  }

  Future<void> _changePassword() async {
    final code = _codeController.text.replaceAll(RegExp(r'\s'), '');
    final password = _passwordController.text;
    final error =
        (code.isEmpty ? 'Please enter the code of the email' : null) ??
            newPasswordError(password) ??
            confirmPasswordError(password, _confirmPasswordController.text);
    if (error != null) {
      context.showSnackBarError(error);
      return;
    }
    await _run(() async {
      if (!_isCodeAccepted) {
        await _auth.verifyOTP(
            email: _sentTo, token: code, type: OtpType.recovery);
        _isCodeAccepted = true;
        if (!mounted) {
          await _auth.signOut();
          return;
        }
      }
      await _auth.updateUser(UserAttributes(password: password));
      _isDone = true;

      var message = 'Your password is changed';
      try {
        await _auth.signOut(scope: SignOutScope.others);
      } catch (_) {
        message += ', but your other devices may still be logged in';
      }
      if (!mounted) return;
      context.showSnackBarSuccess(message);
      if (widget.onDone != null) {
        widget.onDone!();
      } else {
        // The splash page loads the user, then opens their page
        Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const SplashPage()),
            (route) => false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Forgotten password'),
      ),
      body: MaxWidthContainer(
        child: ListView(
          padding: formPadding,
          children: _sentTo == null ? _emailStep() : _codeStep(_sentTo!),
        ),
      ),
    );
  }

  List<Widget> _emailStep() {
    return [
      Text('Enter the email of your account to receive a code.',
          style: TextStyle(fontSize: fontSizeMedium)),
      formSpacer6,
      _field(_emailController, 'Email', Icons.email,
          keyboardType: TextInputType.emailAddress,
          autofillHint: AutofillHints.email,
          onSubmitted: _sendCode),
      formSpacer12,
      _button('Send the code', Icons.send, _sendCode),
    ];
  }

  List<Widget> _codeStep(String email) {
    return [
      Text('Enter the code received at $email.',
          style: TextStyle(fontSize: fontSizeMedium)),
      formSpacer6,
      _field(_codeController, 'Code', Icons.pin,
          keyboardType: TextInputType.number,
          autofillHint: AutofillHints.oneTimeCode,
          enabled: !_isCodeAccepted),
      formSpacer6,
      _field(_passwordController, 'New password', Icons.lock,
          obscure: true, autofillHint: AutofillHints.newPassword),
      formSpacer6,
      _field(_confirmPasswordController, 'Confirm the new password', Icons.lock,
          obscure: true,
          autofillHint: AutofillHints.newPassword,
          onSubmitted: _changePassword),
      formSpacer12,
      _button('Change the password', iconSuccessfulOperation, _changePassword),
      formSpacer6,
      if (!_isCodeAccepted) ..._noEmailHelp(),
    ];
  }

  /// The page never says that an email has no account, so it helps with it here
  List<Widget> _noEmailHelp() {
    return [
      const Divider(),
      Text(
          'No email after a few minutes? Check your spam folder. This address may also not have an account.',
          style: TextStyle(fontSize: fontSizeSmall)),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          _link('Try another address', () => setState(() => _sentTo = null)),
          _link('Create an account',
              () => Navigator.of(context).push(RegisterPage.route())),
        ],
      ),
    ];
  }

  Widget _link(String text, VoidCallback onPressed) {
    return TextButton(
      onPressed: _isLoading ? null : onPressed,
      child: Text(text, style: TextStyle(fontSize: fontSizeSmall)),
    );
  }

  Widget _field(TextEditingController controller, String label, IconData icon,
      {required String autofillHint,
      bool obscure = false,
      bool enabled = true,
      TextInputType? keyboardType,
      VoidCallback? onSubmitted}) {
    return TextFormField(
      controller: controller,
      obscureText: obscure && _isPasswordHidden,
      autocorrect: false,
      autofillHints: [autofillHint],
      textInputAction:
          onSubmitted == null ? TextInputAction.next : TextInputAction.done,
      enabled: enabled,
      keyboardType: keyboardType,
      style: TextStyle(fontSize: fontSizeMedium),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontSize: fontSizeMedium),
        prefixIcon: Icon(icon, size: iconSizeSmall),
        suffixIcon: obscure
            ? ShowPasswordButton(
                isHidden: _isPasswordHidden,
                onPressed: () =>
                    setState(() => _isPasswordHidden = !_isPasswordHidden),
              )
            : null,
      ),
      onFieldSubmitted: (_) => onSubmitted?.call(),
    );
  }

  Widget _button(String text, IconData icon, VoidCallback onPressed) {
    return LoadingButton(
      icon: icon,
      text: text,
      isLoading: _isLoading,
      onPressed: onPressed,
    );
  }
}
