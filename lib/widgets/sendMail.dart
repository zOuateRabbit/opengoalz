import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/postgresql_requests.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:provider/provider.dart';

/// Write a mail to a user if there is one, otherwise to a club
void sendMailDialog(BuildContext context, {int? idClub, String? username}) {
  showDialog(
    context: context,
    builder: (BuildContext context) {
      TextEditingController titleController = TextEditingController();
      TextEditingController messageController = TextEditingController();
      return AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: InputDecoration(
                hintText: 'Enter email title',
              ),
            ),
            SizedBox(height: 10),
            TextField(
              controller: messageController,
              decoration: InputDecoration(
                hintText: 'Enter your email content here',
              ),
              maxLines: 5,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              if (titleController.text.isEmpty) {
                context.showSnackBarError(
                  'The title cannot be empty',
                );
                return;
              }
              if (messageController.text.isEmpty) {
                bool confirmed = await context.showConfirmationDialog(
                    'Your message is empty, do you want to send it anyway?');
                if (!confirmed) {
                  return;
                }
              }

              if (!context.mounted) return;
              final bool isOK = await operationInDB(
                context,
                'INSERT',
                'mails',
                data: {
                  if (username == null) 'id_club_to': idClub,
                  'title': titleController.text,
                  'message': messageController.text,
                  if (username != null) 'username_to': username,
                  'username_from':
                      Provider.of<UserSessionProvider>(context, listen: false)
                          .user
                          .username,
                },
                messageSuccess: 'Mail sent',
              );

              if (!context.mounted) return;
              if (isOK) Navigator.of(context).pop();
            },
            child: persoRowWithIcon(
              Icons.send,
              'Send',
              color: Colors.green,
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: persoCancelRow(),
          ),
        ],
      );
    },
  );
}
