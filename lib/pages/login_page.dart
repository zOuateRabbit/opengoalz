import 'dart:io';
import 'package:flutter/material.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/functions/isValidEmail.dart';
import 'package:opengoalz/provider_user.dart';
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
  final _inputController = TextEditingController();
  // final _passwordController = TextEditingController(text: 'defaultPassword');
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

    setState(() {
      _isLoading = true;
    });

    try {
      await supabase.auth.signInWithPassword(
        email: email,
        password: _passwordController.text,
      );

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
    } on AuthException catch (error) {
      if (!mounted) return;
      context.showSnackBarError(error.message);
    } catch (error) {
      if (!mounted) return;
      if (error is SocketException) {
        context.showSnackBarError(
            'Network error: Unable to connect to server. Check your internet connection.');
      } else {
        context.showSnackBarError('ERROR: $error');
      }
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
        title: Center(
            child: Text(
          'Welcome to $appName !',
          style: TextStyle(fontSize: fontSizeLarge),
        )),
      ),
      body: MaxWidthContainer(
        child: ListView(
          padding: formPadding,
          children: [
            Center(
              child: Image.asset(
                'assets/icon/opengoalz.png',
                height: iconSizeLarge * 6,
                width: iconSizeLarge * 6,
              ),
            ),
            formSpacer6,
            Row(
              children: [
                Expanded(
                    child: TextFormField(
                  controller: _inputController,
                  decoration: InputDecoration(
                    labelText: 'Email',
                    labelStyle: TextStyle(fontSize: fontSizeMedium),
                  ),
                  style: TextStyle(fontSize: fontSizeMedium),
                  keyboardType: TextInputType.emailAddress,
                )),
              ],
            ),
            formSpacer6,
            TextFormField(
              controller: _passwordController,
              decoration: InputDecoration(
                labelText: 'Password',
                labelStyle: TextStyle(fontSize: fontSizeMedium),
              ),
              style: TextStyle(fontSize: fontSizeMedium),
              obscureText: true,
              onFieldSubmitted: (value) {
                if (!_isLoading) {
                  _signIn();
                }
              },
            ),
            formSpacer6,
            if (_isLoading) const LinearProgressIndicator(),
            if (!_isLoading)
              ElevatedButton(
                onPressed: _isLoading ? null : _signIn,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.login),
                    formSpacer6,
                    Text('Login', style: TextStyle(fontSize: fontSizeMedium)),
                  ],
                ),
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
                  Text('Forgot Password ?',
                      style: TextStyle(fontSize: fontSizeSmall)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
