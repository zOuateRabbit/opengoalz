import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Calls onChange at each change on the server, until the function it returns is
/// called
typedef Watch = VoidCallback Function(VoidCallback onChange);

/// The result of [fetch], then again after each change seen by [watch].
///
/// To use with a [StreamBuilder], instead of a chain of `supabase...stream()`:
/// one request brings all the data, and one subscription tells when to repeat it.
/// The changes that come within [delay] are loaded together.
Stream<T> liveQuery<T>({
  required Future<T> Function() fetch,
  required Watch watch,
  Duration delay = const Duration(milliseconds: 500),
}) {
  late final StreamController<T> controller;
  VoidCallback? stopWatching;
  Timer? timer;
  bool hasData = false;
  int lastLoad = 0;

  Future<void> load() async {
    // Each load has its number: the late answers of the ones before are ignored
    final number = ++lastLoad;
    try {
      final data = await fetch();
      if (controller.isClosed || number != lastLoad) return;
      hasData = true;
      controller.add(data);
    } catch (error, stackTrace) {
      if (controller.isClosed || number != lastLoad) return;
      debugPrint('Could not load the data: $error');
      // Better keep showing the last data than an error
      if (!hasData) controller.addError(error, stackTrace);
    }
  }

  controller = StreamController<T>(
    onListen: () {
      stopWatching = watch(() {
        if (controller.isClosed || (timer?.isActive ?? false)) return;
        timer = Timer(delay, load);
      });
      load();
    },
    onCancel: () {
      timer?.cancel();
      stopWatching?.call();
      controller.close();
    },
  );
  return controller.stream;
}

int _numberChannels = 0;

/// Watches the rows of a [table], all or with this [filter], for [liveQuery]
VoidCallback watchRows(SupabaseClient client, String table,
    PostgresChangeFilter? filter, VoidCallback onChange) {
  bool wasConnected = false;
  final channel = client
      .channel('watch_${table}_${_numberChannels++}')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        filter: filter,
        callback: (_) => onChange(),
      )
      .subscribe((status, [error]) {
    if (status != RealtimeSubscribeStatus.subscribed) return;
    if (wasConnected) onChange(); // Changes were missed while disconnected
    wasConnected = true;
  });
  return () => client.removeChannel(channel);
}
