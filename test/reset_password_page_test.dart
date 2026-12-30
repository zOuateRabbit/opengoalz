import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/pages/reset_password_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Stands for the login server: the right code is 12345678
class FakeAuth implements GoTrueClient {
  final calls = <String>[];
  String? sendError;
  String? passwordError;
  bool failSignOutOthers = false;

  @override
  Future<void> resetPasswordForEmail(String email,
      {String? redirectTo, String? captchaToken}) async {
    calls.add('send $email');
    if (sendError != null) throw AuthException('refused', code: sendError);
  }

  @override
  Future<AuthResponse> verifyOTP(
      {String? email,
      String? phone,
      String? token,
      required OtpType type,
      String? redirectTo,
      String? captchaToken,
      String? tokenHash}) async {
    calls.add('verify $email $token ${type.name}');
    if (token != '12345678') {
      throw const AuthException('Token expired', code: 'otp_expired');
    }
    return AuthResponse();
  }

  @override
  Future<UserResponse> updateUser(UserAttributes attributes,
      {String? emailRedirectTo}) async {
    calls.add('password ${attributes.password}');
    if (passwordError != null) throw AuthException(passwordError!);
    return UserResponse.fromJson({});
  }

  @override
  Future<void> signOut({SignOutScope scope = SignOutScope.local}) async {
    calls.add('sign out ${scope.name}');
    if (failSignOutOthers) throw const AuthException('no network');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeAuth auth;
  late int done;
  setUp(() {
    auth = FakeAuth();
    done = 0;
  });

  Future<void> open(WidgetTester tester) => tester.pumpWidget(ScreenUtilInit(
        builder: (context, child) => MaterialApp(
          home: ResetPasswordPage(
              email: 'user@example.com', auth: auth, onDone: () => done++),
        ),
      ));

  Future<void> tap(WidgetTester tester, String text) async {
    // An earlier message can cover the button
    ScaffoldMessenger.of(tester.element(find.byType(ListView)))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester, String code, String password,
      [String? confirm]) async {
    final fields = find.byType(TextFormField);
    if (tester.widget<TextFormField>(fields.at(0)).enabled) {
      await tester.enterText(fields.at(0), code);
    }
    await tester.enterText(fields.at(1), password);
    await tester.enterText(fields.at(2), confirm ?? password);
    await tap(tester, 'Change the password');
  }

  testWidgets('changes the password and logs the other devices out',
      (tester) async {
    await open(tester);
    await tap(tester, 'Send the code');
    await fill(tester, ' 1234 5678 ', 'new-password');
    expect(auth.calls, [
      'send user@example.com',
      'verify user@example.com 12345678 recovery',
      'password new-password',
      'sign out others',
    ]);
    expect(done, 1);
    // Leaving the page keeps the user logged in
    await tester.pumpWidget(const SizedBox());
    expect(auth.calls, isNot(contains('sign out local')));
  });

  testWidgets('refuses a wrong email without asking the server',
      (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextFormField), 'user');
    await tap(tester, 'Send the code');
    expect(auth.calls, isEmpty);
    expect(find.text('Please enter a valid email address'), findsOneWidget);
  });

  testWidgets('does not tell that the email has an account', (tester) async {
    auth.sendError = 'over_email_send_rate_limit';
    await open(tester);
    await tap(tester, 'Send the code');
    expect(find.text('refused'), findsNothing);
    expect(
        find.textContaining('if this address has an account'), findsOneWidget);
    expect(find.text('Change the password'), findsOneWidget);
  });

  testWidgets('without an email, another address can be tried', (tester) async {
    await open(tester);
    await tap(tester, 'Send the code');
    expect(find.text('Create an account'), findsOneWidget);
    await tap(tester, 'Try another address');
    await tester.enterText(find.byType(TextFormField), 'other@example.com');
    await tap(tester, 'Send the code');
    expect(auth.calls, ['send user@example.com', 'send other@example.com']);
  });

  testWidgets('stays on the first step when the email is not sent',
      (tester) async {
    auth.sendError = 'unexpected_failure';
    await open(tester);
    await tap(tester, 'Send the code');
    expect(find.text('refused'), findsOneWidget);
    expect(find.textContaining('Check your emails'), findsNothing);
    expect(find.text('Change the password'), findsNothing);
  });

  testWidgets('refuses a wrong code', (tester) async {
    await open(tester);
    await tap(tester, 'Send the code');
    await fill(tester, '00000000', 'new-password');
    expect(find.text('This code is wrong or too old'), findsOneWidget);
    expect(auth.calls, isNot(contains('password new-password')));
    expect(done, 0);
  });

  testWidgets('checks the new password before using the code', (tester) async {
    await open(tester);
    await tap(tester, 'Send the code');
    await fill(tester, '12345678', 'short');
    await fill(tester, '12345678', 'new-password', 'other-password');
    expect(auth.calls, ['send user@example.com']);
    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  testWidgets('another password can be tried with the same code',
      (tester) async {
    auth.passwordError = 'same password';
    await open(tester);
    await tap(tester, 'Send the code');
    await fill(tester, '12345678', 'old-password');
    expect(find.text('same password'), findsOneWidget);
    auth.passwordError = null;
    await fill(tester, '12345678', 'new-password');
    expect(auth.calls.where((call) => call.startsWith('verify')), hasLength(1));
    expect(done, 1);
  });

  testWidgets('leaving after the code, without a new password, logs out',
      (tester) async {
    auth.passwordError = 'same password';
    await open(tester);
    await tap(tester, 'Send the code');
    await fill(tester, '12345678', 'old-password');
    await tester.pumpWidget(const SizedBox());
    expect(auth.calls.last, 'sign out local');
  });

  testWidgets('says when the other devices could not be logged out',
      (tester) async {
    auth.failSignOutOthers = true;
    await open(tester);
    await tap(tester, 'Send the code');
    await fill(tester, '12345678', 'new-password');
    expect(find.textContaining('other devices may still be logged in'),
        findsOneWidget);
    expect(done, 1);
  });
}
