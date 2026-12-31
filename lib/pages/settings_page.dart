import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/pages/login_page.dart';
import 'package:opengoalz/postgresql_requests.dart';
import 'package:opengoalz/provider_theme_app.dart';
import 'package:opengoalz/widgets/goBack_tool_tip.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static Route route() {
    return MaterialPageRoute<void>(builder: (_) => const SettingsPage());
  }

  static final Future<String> _version = _readVersion();

  static Future<String> _readVersion() async {
    try {
      final PackageInfo packageInfo = await PackageInfo.fromPlatform();
      return packageInfo.version;
    } catch (e) {
      return 'unknown';
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextStyle titleStyle = TextStyle(fontSize: fontSizeMedium);
    final TextStyle subtitleStyle =
        styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: goBackIconButton(context),
      ),
      body: MaxWidthContainer(
        child: ListView(
          children: <Widget>[
            /// Theme
            SwitchListTile(
              secondary: Icon(Icons.brightness_6,
                  color: Colors.amber, size: iconSizeMedium),
              title: Text('Dark theme', style: titleStyle),
              value: Provider.of<ThemeProvider>(context).isDarkTheme,
              onChanged: (_) =>
                  Provider.of<ThemeProvider>(context, listen: false)
                      .toggleTheme(),
              shape: shapePersoRoundedBorder(),
            ),

            /// Version and credits
            FutureBuilder<String>(
              future: _version,
              builder: (context, snapshot) => ListTile(
                leading:
                    Icon(Icons.info, size: iconSizeMedium, color: Colors.blue),
                title: Text('About $appName', style: titleStyle),
                subtitle: Text('Version ${snapshot.data ?? '...'}',
                    style: subtitleStyle),
                onTap: () => _showAbout(context, snapshot.data),
                shape: shapePersoRoundedBorder(),
              ),
            ),

            /// Account deletion
            ListTile(
              leading: Icon(Icons.delete_forever,
                  color: Colors.red, size: iconSizeMedium),
              title: Text('Delete your account', style: titleStyle),
              subtitle: Text(
                  'Your account and all its data are deleted after 30 days',
                  style: subtitleStyle),
              onTap: () => _deleteAccount(context),
              shape: shapePersoRoundedBorder(Colors.red),
            ),
          ],
        ),
      ),
    );
  }

  void _showAbout(BuildContext context, String? version) {
    showAboutDialog(
      context: context,
      applicationIcon: Image.asset('assets/icon/opengoalz.png', width: 80),
      applicationName: appName,
      applicationVersion: version,
      applicationLegalese: '© $appName 2024',
      children: <Widget>[
        formSpacer12,
        const Text('Thank you for playing, we hope you enjoy it! '
            'If you have questions, come and ask them on our Discord server.'),
      ],
    );
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final bool isConfirmed = await context
        .showConfirmationDialog('Are you sure you want to delete your account? '
            'You will have 30 days to change your mind.');
    if (!isConfirmed || !context.mounted) return;

    final bool isOK = await operationInDB(context, 'UPDATE', 'profiles',
        data: {
          'date_delete': DateTime.now()
              .add(const Duration(days: 30))
              .toUtc()
              .toIso8601String(),
        },
        matchCriteria: {'uuid_user': supabase.auth.currentUser!.id},
        messageSuccess:
            'Your account will be deleted in 30 days. You can still log in to cancel the deletion.');
    if (!isOK) return;

    await supabase.auth.signOut();
    if (!context.mounted) return;
    Navigator.of(context)
        .pushAndRemoveUntil(LoginPage.route(), (route) => false);
  }
}
