import 'package:flutter/material.dart';

/// Error inside a page (for a whole page, see ErrorWithBackButton)
Widget ErrorTextWidget(String text) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.error, color: Colors.red),
      const SizedBox(width: 3.0),
      Flexible(
        child: Text(
          text.replaceFirst('Exception: ', ''),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}
