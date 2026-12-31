import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/pages/mails_page.dart';

/// Number of unread mails of the user and of their selected club
int countUnreadMails(Profile user) => [
      ...user.mails,
      ...?user.selectedClub?.mails,
    ].where((mail) => mail.dateDelete == null && !mail.isRead).length;

/// Opens the mails, with the number of unread ones
Widget mailToolTip(BuildContext context, Profile user) {
  final unread = countUnreadMails(user);
  return IconButton(
    tooltip: unread == 0 ? 'Mails' : 'Mails ($unread unread)',
    onPressed: () => Navigator.push(context, MailsPage.route()),
    icon: Badge.count(
      count: unread,
      isLabelVisible: unread > 0,
      child: Icon(iconMails,
          size: iconSizeMedium,
          color: unread == 0 ? Colors.green : Colors.orange),
    ),
  );
}
