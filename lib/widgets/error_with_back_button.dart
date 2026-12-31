import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/widgets/page_frame.dart';

/// An error that takes the place of what could not be shown
class ErrorWithBackButton extends StatelessWidget {
  final String errorMessage;

  const ErrorWithBackButton({super.key, required this.errorMessage});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return PageFrame(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: maxWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 48, color: colors.error),
                formSpacer12,
                Text(
                  'Something went wrong',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: fontSizeLarge,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                formSpacer6,
                SelectableText(
                  // The word added by Dart in front of the messages of the app
                  errorMessage.replaceFirst(RegExp(r'^Exception: '), ''),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: fontSizeMedium),
                ),
                if (Navigator.canPop(context)) ...[
                  formSpacer12,
                  FilledButton.tonalIcon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back),
                    label: Text('Go back',
                        style: TextStyle(fontSize: fontSizeMedium)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
