import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Calls onChange at each change on the server, until the function it returns is
/// called
typedef Watch = VoidCallback Function(VoidCallback onChange);

/// What to watch for some data, with a [key] that changes when it is not the same
typedef DataWatch = ({Object key, Watch watch});

/// The result of [fetch], then again after each change seen by [watch] or by
/// [watchData], for what is only known once the data is there.
///
/// To use with a [StreamBuilder], instead of a chain of `supabase...stream()`:
/// one request brings all the data, and one subscription tells when to repeat it.
/// The changes that come within [delay] are loaded together.
Stream<T> liveQuery<T>({
  required Future<T> Function() fetch,
  Watch? watch,
  DataWatch Function(T data)? watchData,
  Duration delay = const Duration(milliseconds: 500),
}) {
  late final StreamController<T> controller;
  VoidCallback? stopWatching;
  VoidCallback? stopWatchingData;
  Object? watchedData;
  Timer? timer;
  bool hasData = false;
  int lastLoad = 0;

  late final VoidCallback onChange;

  Future<void> load() async {
    // Each load has its number: the late answers of the ones before are ignored
    final number = ++lastLoad;
    try {
      final data = await fetch();
      if (controller.isClosed || number != lastLoad) return;
      hasData = true;
      final toWatch = watchData?.call(data);
      if (toWatch != null && toWatch.key != watchedData) {
        stopWatchingData?.call();
        watchedData = toWatch.key;
        stopWatchingData = toWatch.watch(onChange);
      }
      controller.add(data);
    } catch (error, stackTrace) {
      if (controller.isClosed || number != lastLoad) return;
      debugPrint('Could not load the data: $error');
      // Better keep showing the last data than an error
      if (!hasData) controller.addError(error, stackTrace);
    }
  }

  onChange = () {
    if (controller.isClosed || (timer?.isActive ?? false)) return;
    timer = Timer(delay, load);
  };
  controller = StreamController<T>(
    onListen: () {
      stopWatching = watch?.call(onChange);
      load();
    },
    onCancel: () {
      timer?.cancel();
      stopWatching?.call();
      stopWatchingData?.call();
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

/// Watches the rows whose [column] is [value], for [liveQuery]
Watch watchEqual(
        SupabaseClient client, String table, String column, Object value) =>
    (onChange) => watchRows(
        client,
        table,
        PostgresChangeFilter(
            type: PostgresChangeFilterType.eq, column: column, value: value),
        onChange);

/// Watches the rows whose [column] is one of the [ids], for [liveQuery]: the
/// server accepts 100 of them at most
DataWatch watchIds(
    SupabaseClient client, String table, String column, Iterable<int> ids) {
  final watched = (ids.toSet().toList()..sort()).take(100).toList();
  return (
    key: watched.join(','),
    watch: (onChange) => watched.isEmpty
        ? () {}
        : watchRows(
            client,
            table,
            PostgresChangeFilter(
                type: PostgresChangeFilterType.inFilter,
                column: column,
                value: watched),
            onChange),
  );
}

/// Several things to watch together
DataWatch watchAll(List<DataWatch> watches) => (
      key: watches.map((watch) => watch.key).join('|'),
      watch: (onChange) {
        final stops = [for (final watch in watches) watch.watch(onChange)];
        return () {
          for (final stop in stops) {
            stop();
          }
        };
      },
    );
