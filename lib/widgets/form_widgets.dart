import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';

/// Shows or hides what is typed in a password field
class ShowPasswordButton extends StatelessWidget {
  const ShowPasswordButton(
      {super.key, required this.isHidden, required this.onPressed});

  final bool isHidden;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: isHidden ? 'Show the password' : 'Hide the password',
      icon: Icon(isHidden ? Icons.visibility : Icons.visibility_off,
          size: iconSizeSmall),
      onPressed: onPressed,
    );
  }
}

/// Main button of a form. It keeps its place while the request runs
class LoadingButton extends StatelessWidget {
  const LoadingButton({
    super.key,
    required this.icon,
    required this.text,
    required this.isLoading,
    required this.onPressed,
  });

  final IconData icon;
  final String text;
  final bool isLoading;

  /// Null when the form can not be sent yet
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      onPressed: isLoading ? null : onPressed,
      icon: isLoading
          ? SizedBox.square(
              dimension: iconSizeSmall,
              child: const CircularProgressIndicator(strokeWidth: 3),
            )
          : Icon(icon, size: iconSizeSmall),
      label: Text(text, style: TextStyle(fontSize: fontSizeMedium)),
    );
  }
}
