import 'package:flutter/material.dart';

/// Shows [child] alone, or in a page of its own when there is none around it:
/// a page that is loading or has failed still has a background and a way back
class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isInPage = Scaffold.maybeOf(context) != null ||
        context.findAncestorWidgetOfExactType<Dialog>() != null;
    if (isInPage) return child;
    if (ModalRoute.of(context) is PopupRoute) {
      return Dialog(
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      );
    }
    return Scaffold(appBar: AppBar(), body: child);
  }
}
