import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';

/// Shows a message at the bottom of the screen. The messenger outlives the
/// pages and dialogs: take it before waiting for the server
/// (`ScaffoldMessenger.of(context)`) to show the result even if they are closed
extension MessengerSnackBar on ScaffoldMessengerState {
  void show(String message, {Icon? icon, Color? backgroundColor}) {
    showSnackBar(
      SnackBar(
        content: Row(
          children: [
            if (icon != null) ...[icon, formSpacer3],
            Expanded(
              child: Text(message, style: TextStyle(fontSize: fontSizeSmall)),
            ),
          ],
        ),
        backgroundColor: backgroundColor,
        showCloseIcon: true,
      ),
    );
  }

  void showSuccess(String message) =>
      show(message, icon: Icon(iconSuccessfulOperation, color: Colors.green));

  void showError(String message, {Icon? icon}) =>
      show(message, icon: icon ?? Icon(iconError), backgroundColor: Colors.red);
}

/// Set of extension methods to easily display a snackbar
extension ShowSnackBar on BuildContext {
  void showSnackBar(String message, {Icon? icon, Color? backgroundColor}) =>
      ScaffoldMessenger.of(this)
          .show(message, icon: icon, backgroundColor: backgroundColor);

  /// Displays a snackbar indicating success
  void showSnackBarSuccess(String message, {Icon? icon}) {
    icon ??= Icon(iconSuccessfulOperation, color: Colors.green);
    showSnackBar(message, icon: icon);
  }

  /// Displays a red snackbar indicating error
  void showSnackBarError(String message, {Icon? icon}) {
    // icon ??= Icon(iconError, color: Colors.red);
    icon ??= Icon(iconError);
    showSnackBar(message, icon: icon, backgroundColor: Colors.red);
  }

  void showSnackBarPostgreSQLError(String message, {Icon? icon}) {
    // Set default icon to error icon
    // icon ??= Icon(iconPostgreSQLError, color: Colors.red);
    icon ??= Icon(iconPostgreSQLError);
    showSnackBarError(message, icon: icon);
  }
}

extension ConfirmationDialog on BuildContext {
  /// A message to close with OK
  Future<void> showInfoDialog(String text) {
    return showDialog<void>(
      context: this,
      builder: (context) => AlertDialog(
        content: Text(text, style: TextStyle(fontSize: fontSizeMedium)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('OK', style: TextStyle(fontSize: fontSizeMedium)),
          ),
        ],
      ),
    );
  }

  Future<bool> showConfirmationDialog(String text) async {
    return await showDialog(
          context: this,
          builder: (BuildContext context) {
            return AlertDialog(
              // title: Text('Confirmation'),
              content: Text(text, style: TextStyle(fontSize: fontSizeMedium)),
              actions: <Widget>[
                TextButton(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        iconSuccessfulOperation,
                        size: iconSizeMedium,
                        color: Colors.green,
                      ),
                      formSpacer3,
                      Text('Confirm',
                          style: TextStyle(fontSize: fontSizeMedium)),
                    ],
                  ),
                  onPressed: () {
                    Navigator.of(context).pop(true); // Return true
                  },
                ),
                TextButton(
                  child: persoCancelRow(),
                  onPressed: () {
                    Navigator.of(context).pop(false); // Return false
                  },
                ),
              ],
            );
          },
        ) ??
        false;
  }
}

extension ConfirmationDialogWith2Options on BuildContext {
  Future<bool> showConfirmationDialogWith2Options(
      String text, String textOpt1, String textOpt2) async {
    return await showDialog(
          context: this,
          builder: (BuildContext context) {
            return AlertDialog(
              // title: Text('Confirmation'),
              content: Text(text),
              actions: <Widget>[
                TextButton(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        iconSuccessfulOperation,
                        color: Colors.green,
                      ),
                      SizedBox(width: 3.0),
                      Text(textOpt1),
                    ],
                  ),
                  onPressed: () {
                    Navigator.of(context).pop(true); // Return true
                  },
                ),
                TextButton(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        iconSuccessfulOperation,
                        color: Colors.green,
                      ),
                      SizedBox(width: 3.0),
                      Text(textOpt2),
                    ],
                  ),
                  onPressed: () {
                    Navigator.of(context).pop(false); // Return false
                  },
                ),
              ],
            );
          },
        ) ??
        false;
  }
}
