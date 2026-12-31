import 'package:flutter/material.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/pages/settings_page.dart';
import 'package:opengoalz/pages/user_page/user_page_clubs_tab.dart';
import 'package:opengoalz/pages/user_page/user_page_players_tab.dart';
import 'package:opengoalz/pages/user_page/user_page_user_tab.dart';
import 'package:opengoalz/postgresql_requests.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/pages/login_page.dart';
import 'package:opengoalz/widgets/appDrawer.dart';
import 'package:opengoalz/models/mails/mailsWidget.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:opengoalz/widgets/perso_alert_dialog_box.dart';
import 'package:opengoalz/widgets/sendMail.dart';
import 'package:opengoalz/widgets/tab_widget_with_icon.dart';
import 'package:opengoalz/widgets/tickingTime.dart';
import 'package:provider/provider.dart';
import 'package:opengoalz/models/profile_service.dart';
import 'package:opengoalz/widgets/error_with_back_button.dart';

class UserPage extends StatefulWidget {
  final String? userName;
  final String? uuidUser;

  const UserPage({super.key, this.userName, this.uuidUser});

  static Route<void> route({String? userName, String? uuidUser}) {
    return MaterialPageRoute(
      builder: (context) => UserPage(userName: userName, uuidUser: uuidUser),
    );
  }

  @override
  State<UserPage> createState() => _UserPageState();
}

class _UserPageState extends State<UserPage> {
  late Stream<Profile?> _userStream;
  bool _hasShownDeletionDialog =
      false; // Flag to ensure the dialog is shown only once

  @override
  void initState() {
    super.initState();
    if (widget.userName != null || widget.uuidUser != null) {
      final connectedUser =
          Provider.of<UserSessionProvider>(context, listen: false).user;
      if (widget.userName == connectedUser.username ||
          widget.uuidUser == connectedUser.id) {
        // Use the data from the provider if the username or UUID matches the connected user
        _userStream = Stream.value(connectedUser);
      } else {
        // Fetch the data from the database if the username or UUID does not match the connected user
        _userStream = ProfileService().streamProfile(
            widget.uuidUser != null ? 'uuid_user' : 'username',
            (widget.uuidUser ?? widget.userName)!,
            connectedUser);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.userName != null || widget.uuidUser != null) {
      return StreamBuilder<Profile?>(
        stream: _userStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return loadingCircularAndText('Loading user...');
          } else if (snapshot.hasError) {
            return ErrorWithBackButton(errorMessage: snapshot.error.toString());
          } else if (!snapshot.hasData) {
            return ErrorWithBackButton(errorMessage: 'User not found');
          }
          Profile user = snapshot.data!;
          return _buildUserWidget(user);
        },
      );
    } else {
      return Consumer<UserSessionProvider>(
        builder: (context, session, child) {
          Profile? user = session.user;
          return _buildUserWidget(user);
        },
      );
    }
  }

  Widget _buildUserWidget(Profile? user) {
    if (user == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('User not found, please try again',
                style: TextStyle(fontSize: fontSizeMedium)),
            formSpacer12,
            ElevatedButton(
              onPressed: () async {
                await supabase.auth.signOut();
                if (!mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  LoginPage.route(),
                  (route) => false,
                );
              },
              child:
                  Text('Reset App', style: TextStyle(fontSize: fontSizeMedium)),
            ),
          ],
        ),
      );
    }

    // Show dialog if the connected user's account is marked for deletion
    if (user.isConnectedUser &&
        user.dateDelete != null &&
        !_hasShownDeletionDialog) {
      _hasShownDeletionDialog = true; // Set the flag to true
      WidgetsBinding.instance.addPostFrameCallback(
        (_) {
          _showAccountDeletionDialog(context, user);
        },
      );
    }

    final int clubCount = user.clubs.length;
    final int playerCount = user.playersIncarnated.length;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: user.getUserName(context),
        actions: [
          /// Account deletion notice
          if (user.dateDelete != null)
            IconButton(
              tooltip: 'Account scheduled for deletion',
              icon:
                  Icon(Icons.warning, size: iconSizeMedium, color: Colors.red),
              onPressed: () => _showAccountDeletionDialog(context, user),
            ),

          if (user.isConnectedUser) ...[
            mailToolTip(context, user),
            _connectedUserMenu(),
          ] else ...[
            IconButton(
              tooltip: 'Send a mail',
              onPressed: () => sendMailDialog(context, username: user.username),
              icon: Icon(Icons.quick_contacts_mail, size: iconSizeMedium),
            ),
            user.returnToConnectedUserIconButton(context),
          ],
        ],
      ),
      drawer: const AppDrawer(),
      body: MaxWidthContainer(
          child: DefaultTabController(
        length: 3,
        child: Column(
          children: [
            TabBar(
              tabs: [
                buildTabWithIcon(
                    icon: iconClub,
                    text: clubCount == 0
                        ? 'No club'
                        : clubCount == 1
                            ? '1 club'
                            : '$clubCount clubs',
                    iconColor: clubCount == 0 ? Colors.red : Colors.green),
                buildTabWithIcon(
                    icon: iconPlayers,
                    text: playerCount == 0
                        ? 'No player'
                        : playerCount == 1
                            ? '1 player'
                            : '$playerCount players',
                    iconColor: playerCount == 0 ? Colors.red : Colors.green),
                buildTabWithIcon(icon: Icons.description, text: 'User'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  UserPageClubsTab(user: user),
                  UserPagePlayersTab(user: user),
                  UserPageUserTab(user: user),
                ],
              ),
            ),
          ],
        ),
      )),
    );
  }

  Widget _connectedUserMenu() {
    PopupMenuItem<VoidCallback> item(
            IconData icon, String text, VoidCallback action,
            {Color color = Colors.green}) =>
        PopupMenuItem(
            value: action, child: persoRowWithIcon(icon, text, color: color));

    return PopupMenuButton<VoidCallback>(
      tooltip: 'Settings and log out',
      icon: Icon(Icons.more_vert, size: iconSizeMedium, color: Colors.green),
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        item(Icons.settings, 'Settings',
            () => Navigator.of(this.context).push(SettingsPage.route())),
        item(Icons.refresh, 'Reload', _reload),
        item(Icons.logout, 'Log out', _logOut, color: Colors.red),
      ],
    );
  }

  Future<void> _reload() async {
    final bool isLoaded =
        await Provider.of<UserSessionProvider>(context, listen: false)
            .tryFetchUser(context, userId: supabase.auth.currentUser!.id);
    if (!isLoaded || !mounted) return;
    context.showSnackBarSuccess('Everything is reloaded');
    Navigator.of(context)
        .pushAndRemoveUntil(UserPage.route(), (route) => false);
  }

  Future<void> _logOut() async {
    final bool isConfirmed = await context
        .showConfirmationDialog('Are you sure you want to log out?');
    if (!isConfirmed) return;
    await supabase.auth.signOut();
    if (!mounted) return;
    Navigator.of(context)
        .pushAndRemoveUntil(LoginPage.route(), (route) => false);
  }

  void _showAccountDeletionDialog(BuildContext context, Profile user) {
    /// If the account is not scheduled for deletion, show an error message
    if (user.dateDelete == null) {
      context.showSnackBarError('Account is not scheduled for deletion.');
      return;
    }

    /// Show a dialog with the date scheduled for deletion
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return persoAlertDialogWithConstrainedContent(
          title: ListTile(
            leading:
                Icon(Icons.warning, color: Colors.red, size: iconSizeLarge),
            title: Text(
              'Account scheduled for deletion on ${formatDate(user.dateDelete!)}.',
              style: TextStyle(
                  fontSize: fontSizeMedium, fontWeight: FontWeight.bold),
            ),
            subtitle: tickingTimeWidget(user.dateDelete!),
            shape: shapePersoRoundedBorder(),
          ),
          content: formSpacer3,
          actions: [
            /// Button to cancel the account deletion
            if (user.isConnectedUser)
              TextButton(
                onPressed: () async {
                  bool cancelConfirmed = await context.showConfirmationDialog(
                      'Are you sure you want to cancel the account deletion?');
                  if (cancelConfirmed == true) {
                    /// Cancel deletion by setting date_delete to null
                    if (!context.mounted) return;
                    final bool isOK = await operationInDB(
                        context, 'UPDATE', 'profiles',
                        data: {
                          'date_delete': null, // Cancel the deletion
                        },
                        matchCriteria: {
                          'uuid_user': supabase.auth.currentUser!.id
                        },
                        messageSuccess:
                            'Account deletion cancelled successfully. Glad to have you back!');

                    if (!isOK) return;
                    await supabase.auth.signOut(); // Sign out the user
                    if (!context.mounted) return;
                    Navigator.of(context).pushAndRemoveUntil(
                      LoginPage.route(),
                      (route) => false,
                    );
                  }
                },
                child: persoRowWithIcon(
                  Icons.cancel,
                  'Cancel Deletion',
                  color: Colors.orange,
                ),
              ),

            /// Button to close the dialog
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(iconSuccessfulOperation,
                      size: iconSizeMedium, color: Colors.green),
                  formSpacer3,
                  Text('Ok', style: TextStyle(fontSize: fontSizeMedium)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
