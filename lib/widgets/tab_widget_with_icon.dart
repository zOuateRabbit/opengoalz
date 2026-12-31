import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';

Widget buildTabWithIcon({
  required String text,
  Color iconColor = Colors.green,
  IconData? icon,
}) {
  return Tab(
    // A long title gets smaller rather than cut
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: iconColor, size: iconSizeSmall),
            formSpacer3,
          ],
          Text(text, style: TextStyle(fontSize: fontSizeMedium)),
        ],
      ),
    ),
  );
}
