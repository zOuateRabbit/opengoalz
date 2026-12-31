import 'dart:async';

import 'package:opengoalz/constants.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Loads the clubs whose names are shown on the cards.
///
/// The clubs asked by all the cards drawn together come with one request.
class ClubNames {
  ClubNames({SupabaseClient? client}) : _client = client ?? supabase;

  final SupabaseClient _client;
  Map<int, Completer<Map<String, dynamic>?>> _asked = {};

  /// The row of this club, null if there is none
  Future<Map<String, dynamic>?> fetch(int idClub) {
    if (_asked.isEmpty) scheduleMicrotask(_load);
    return _asked.putIfAbsent(idClub, Completer.new).future;
  }

  Future<void> _load() async {
    final asked = _asked;
    _asked = {};
    try {
      final rows = await _client
          .from('clubs')
          .select()
          .inFilter('id', asked.keys.toList());
      final clubs = {for (final row in rows) row['id'] as int: row};
      asked.forEach((id, completer) => completer.complete(clubs[id]));
    } catch (error, stackTrace) {
      for (final completer in asked.values) {
        completer.completeError(error, stackTrace);
      }
    }
  }
}

final clubNames = ClubNames();
