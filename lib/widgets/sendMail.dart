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
    builder: (context) => _SendMailDialog(idClub: idClub, username: username),
  );
}

class _SendMailDialog extends StatefulWidget {
  const _SendMailDialog({required this.idClub, required this.username});

  final int? idClub;
  final String? username;

  @override
  State<_SendMailDialog> createState() => _SendMailDialogState();
}

class _SendMailDialogState extends State<_SendMailDialog> {
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final title = _titleController.text.trim();
    final message = _messageController.text.trim();
    if (title.isEmpty) {
      context.showSnackBarError('The title cannot be empty');
      return;
    }
    if (message.isEmpty) {
      final isConfirmed = await context.showConfirmationDialog(
          'Your message is empty, do you want to send it anyway?');
      if (!isConfirmed || !mounted) return;
    }

    setState(() => _isSending = true);
    final username = widget.username;
    final isOk = await operationInDB(
      context,
      'INSERT',
      'mails',
      data: {
        if (username == null) 'id_club_to': widget.idClub,
        if (username != null) 'username_to': username,
        'title': title,
        'message': message,
        // Not the user on screen, who may be a visited one
        'username_from':
            Provider.of<UserSessionProvider>(context, listen: false)
                .connectedUsername,
      },
      messageSuccess: 'Mail sent',
    );
    if (!mounted) return;
    if (isOk) {
      Navigator.of(context).pop();
    } else {
      setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.username == null
          ? 'Mail to the club'
          : 'Mail to ${widget.username}'),
      content: SizedBox(
        width: maxWidth * 0.8,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleController,
              autofocus: true,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            formSpacer12,
            TextField(
              controller: _messageController,
              decoration: const InputDecoration(
                labelText: 'Message',
                alignLabelWithHint: true,
              ),
              minLines: 4,
              maxLines: 8,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: persoCancelRow(),
        ),
        TextButton(
          onPressed: _isSending ? null : _send,
          child: persoRowWithIcon(Icons.send, 'Send', color: Colors.green),
        ),
      ],
    );
  }
}
