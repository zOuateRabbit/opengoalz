import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';

/// Title of a page on two lines: what the page shows, and [about] under it
/// (usually the name of the club), so that both fit on a phone
class PageTitle extends StatelessWidget {
  final String text;
  final Widget about;

  const PageTitle(this.text, {super.key, required this.about});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: fontSizeMedium),
        ),
        about,
      ],
    );
  }
}
