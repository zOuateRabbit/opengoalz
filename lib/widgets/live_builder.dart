import 'package:flutter/material.dart';

/// A [StreamBuilder] that opens its stream once, and again only when [id]
/// changes.
///
/// Creating a stream directly in `build` closes and reopens the live
/// subscription, with a new request to the server, each time the widget is
/// redrawn.
class LiveBuilder<T> extends StatefulWidget {
  const LiveBuilder(
      {super.key, required this.id, required this.open, required this.builder});

  /// What the stream depends on, compared with `==`
  final Object? id;
  final Stream<T> Function() open;
  final AsyncWidgetBuilder<T> builder;

  @override
  State<LiveBuilder<T>> createState() => _LiveBuilderState<T>();
}

class _LiveBuilderState<T> extends State<LiveBuilder<T>> {
  late Stream<T> _stream = widget.open();

  @override
  void didUpdateWidget(LiveBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) _stream = widget.open();
  }

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<T>(stream: _stream, builder: widget.builder);
}
