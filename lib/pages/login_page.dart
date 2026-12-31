import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/functions/isValidEmail.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/form_widgets.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:provider/provider.dart';
import 'user_page/user_page.dart';
import 'register_page.dart';
import 'reset_password_page.dart';
import '../constants.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.email});

  static Route<void> route({String? email}) {
    return MaterialPageRoute(builder: (context) => LoginPage(email: email));
  }

  final String? email;

  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _isLoading = false;
  bool _isPasswordHidden = true;
  final _inputController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.email != null) {
      // If email is passed as argument, prewrite it
      _inputController.text = widget.email!;
    } else {
      // Otherwise we check if there is a saved email in the shared preferences
      _loadSavedEmail();
    }
  }

  Future<void> _loadSavedEmail() async {
    final prefs = await SharedPreferences.getInstance();
    final savedEmail = prefs.getString('emailOrUsername');
    // Older versions also saved usernames
    // The user may have left the page, or already typed something
    if (!mounted || _inputController.text.isNotEmpty) return;
    if (savedEmail != null && isValidEmail(savedEmail)) {
      _inputController.text = savedEmail;
    }
  }

  Future<void> _signIn() async {
    final email = _inputController.text.trim();
    if (!isValidEmail(email)) {
      context.showSnackBarError('Please enter a valid email address');
      return;
    }

    if (_passwordController.text.isEmpty) {
      context.showSnackBarError('Please enter your password');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      await supabase.auth.signInWithPassword(
        email: email,
        password: _passwordController.text,
      );

      // Lets the browser or the phone offer to save the password
      TextInput.finishAutofillContext();

      // Save the email to SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('emailOrUsername', email);

      // Fetch user data and initialize UserSessionProvider
      if (!mounted) return;
      final userSessionProvider =
          Provider.of<UserSessionProvider>(context, listen: false);
      await userSessionProvider.providerFetchUser(context,
          userId: supabase.auth.currentUser!.id);

      if (!mounted) return;
      Navigator.of(context)
          .pushAndRemoveUntil(UserPage.route(), (route) => false);
    } on AuthRetryableFetchException {
      if (!mounted) return;
      context.showSnackBarError(
          'Unable to connect to the server. Check your internet connection.');
    } on AuthException catch (error) {
      if (!mounted) return;
      context.showSnackBarError(error.message);
    } catch (error) {
      if (!mounted) return;
      context.showSnackBarError('Unable to log in: $error');
    }
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Welcome to $appName'),
        centerTitle: true,
      ),
      body: MaxWidthContainer(
        child: AutofillGroup(
            child: ListView(
          padding: formPadding,
          children: [
            Center(
              child: Image.asset(
                'assets/icon/opengoalz.png',
                height: iconSizeLarge * 5,
                width: iconSizeLarge * 5,
                semanticLabel: appName,
              ),
            ),
            formSpacer6,
            TextFormField(
              controller: _inputController,
              decoration: InputDecoration(
                labelText: 'Email',
                labelStyle: TextStyle(fontSize: fontSizeMedium),
                prefixIcon: Icon(Icons.email, size: iconSizeSmall),
              ),
              style: TextStyle(fontSize: fontSizeMedium),
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
            ),
            formSpacer6,
            TextFormField(
              controller: _passwordController,
              decoration: InputDecoration(
                labelText: 'Password',
                labelStyle: TextStyle(fontSize: fontSizeMedium),
                prefixIcon: Icon(Icons.lock, size: iconSizeSmall),
                suffixIcon: ShowPasswordButton(
                  isHidden: _isPasswordHidden,
                  onPressed: () =>
                      setState(() => _isPasswordHidden = !_isPasswordHidden),
                ),
              ),
              style: TextStyle(fontSize: fontSizeMedium),
              obscureText: _isPasswordHidden,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (value) {
                if (!_isLoading) {
                  _signIn();
                }
              },
            ),
            formSpacer12,
            LoadingButton(
              icon: Icons.login,
              text: 'Log in',
              isLoading: _isLoading,
              onPressed: _signIn,
            ),
            formSpacer6,
            TextButton(
              onPressed: () {
                Navigator.of(context).push(RegisterPage.route());
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.person_add),
                  formSpacer6,
                  Text("I don't have an account",
                      style: TextStyle(fontSize: fontSizeSmall)),
                ],
              ),
            ),
            formSpacer6,
            TextButton(
              onPressed: () {
                Navigator.of(context).push(ResetPasswordPage.route(
                    email: _inputController.text.trim()));
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_open),
                  formSpacer6,
                  Text('Forgotten password?',
                      style: TextStyle(fontSize: fontSizeSmall)),
                ],
              ),
            ),
          ],
        )),
      ),
    );
  }
}
