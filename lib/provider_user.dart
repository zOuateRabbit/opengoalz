import 'dart:async';
import 'package:flutter/material.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/mails/mail.dart';
import 'package:opengoalz/models/playerFavorite/player_favorite.dart';
import 'package:opengoalz/models/playerPoaching/player_poaching.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/handleFatalError.dart';

typedef Rows = List<Map<String, dynamic>>;

/// Live rows of [table] where [column] is [value]
typedef WatchRows = Stream<Rows> Function(
    String table, String column, Object value,
    {String? orderBy, bool ascending});

Stream<Rows> _watchSupabase(String table, String column, Object value,
    {String? orderBy, bool ascending = false}) {
  final rows =
      supabase.from(table).stream(primaryKey: ['id']).eq(column, value);
  return orderBy == null ? rows : rows.order(orderBy, ascending: ascending);
}

/// The user shown in the app (the connected one, or a visited one), with their
/// clubs, players and mails, kept up to date by live subscriptions.
///
/// There is one subscription per list: it is closed when the user or the
/// selected club changes, and on [stop].
class UserSessionProvider extends ChangeNotifier {
  /// The parameters are only given by the tests, which have no server
  UserSessionProvider({WatchRows? watch, String? Function()? connectedUserId})
      : _watch = watch ?? _watchSupabase,
        _connectedUserId =
            connectedUserId ?? (() => supabase.auth.currentUser?.id);

  final WatchRows _watch;
  final String? Function() _connectedUserId;

  Profile? _user;
  Profile get user => _user!;

  /// Name of the user who is logged in, also while visiting another one
  String? _connectedUsername;
  String? get connectedUsername => _connectedUsername;

  StreamSubscription<Rows>? _profileSubscription;
  final List<StreamSubscription<Rows>> _userSubscriptions = [];
  final List<StreamSubscription<Rows>> _clubSubscriptions = [];

  /// Club asked by the user, their default club otherwise
  int? _requestedIdClub;

  /// Club of the current [_clubSubscriptions]
  int? _watchedIdClub;

  /// Loads a user, then keeps them up to date. Throws if they can't be loaded:
  /// the previous user then stays
  Future<void> providerFetchUser(BuildContext context,
      {String? userId, String? userName, int? selectedIdClub}) {
    assert(userId != null || userName != null,
        'User ID or username must be provided');
    final completer = Completer<void>();
    late final StreamSubscription<Rows> subscription;

    void fail(Object error, [StackTrace? stackTrace]) {
      if (completer.isCompleted) {
        // The last data stays on screen
        debugPrint('Live update of the user failed: $error');
        return;
      }
      subscription.cancel();
      completer.completeError(error, stackTrace);
    }

    subscription = _watch('profiles', userId != null ? 'uuid_user' : 'username',
            (userId ?? userName)!)
        .listen((rows) {
      if (rows.isEmpty) {
        final message =
            'User ${userId != null ? 'with id [$userId]' : 'with username [$userName]'} not found';
        // Deleted while they were on screen
        if (completer.isCompleted && context.mounted) {
          handleFatalError(context, message);
        }
        fail(Exception(message));
        return;
      }
      final Profile newUser;
      try {
        newUser =
            Profile.fromMap(rows.first, connectedUserId: _connectedUserId());
      } catch (error, stackTrace) {
        fail(error, stackTrace);
        return;
      }

      if (!completer.isCompleted) {
        // The new user is received: the previous one can go
        stop();
        _profileSubscription = subscription;
        _requestedIdClub = selectedIdClub;
        _replaceUser(newUser);
        _watchUser();
        completer.complete();
      } else {
        final bool isRenamed = newUser.username != user.username;
        _replaceUser(newUser);
        if (isRenamed) _watchUser();
      }
      notifyListeners();
    }, onError: fail);

    return completer.future;
  }

  /// Same as [providerFetchUser], but shows the error instead of throwing it.
  /// Returns whether the user is loaded
  Future<bool> tryFetchUser(BuildContext context,
      {String? userId, String? userName, int? selectedIdClub}) async {
    try {
      await providerFetchUser(context,
          userId: userId, userName: userName, selectedIdClub: selectedIdClub);
      return true;
    } catch (error) {
      if (context.mounted) {
        context.showSnackBarError('Unable to load the user: $error');
      }
      return false;
    }
  }

  /// Closes the live subscriptions, for example when the user logs out
  void stop() {
    _profileSubscription?.cancel();
    _profileSubscription = null;
    _cancelAll(_userSubscriptions);
    _cancelAll(_clubSubscriptions);
    _watchedIdClub = null;
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  void _cancelAll(List<StreamSubscription<Rows>> subscriptions) {
    for (final subscription in subscriptions) {
      subscription.cancel();
    }
    subscriptions.clear();
  }

  /// Subscribes to rows, then tells the widgets after each update
  void _listen(List<StreamSubscription<Rows>> subscriptions, Stream<Rows> rows,
      void Function(Rows rows) onRows) {
    subscriptions.add(rows.listen((rows) {
      onRows(rows);
      notifyListeners();
    },
        onError: (Object error) =>
            debugPrint('Live update of the user data failed: $error')));
  }

  /// Same user with new values: their lists stay until they are received again
  void _replaceUser(Profile newUser) {
    final Profile? previous = _user;
    if (previous != null && previous.id == newUser.id) {
      newUser
        ..clubs = previous.clubs
        ..selectedClub = previous.selectedClub
        ..playersIncarnated = previous.playersIncarnated
        ..mails = previous.mails;
    }
    _user = newUser;
    if (newUser.isConnectedUser) _connectedUsername = newUser.username;
    _selectClub();
  }

  /// Follows the mails, players and clubs of the user
  void _watchUser() {
    _cancelAll(_userSubscriptions);
    final String username = user.username;

    _listen(
        _userSubscriptions,
        _watch('mails', 'username_to', username, orderBy: 'created_at'),
        (rows) => user.mails = rows.map(Mail.fromMap).toList());

    _listen(
        _userSubscriptions,
        _watch('players', 'username', username),
        (rows) => user.playersIncarnated =
            rows.map((row) => Player.fromMap(row, user)).toList());

    _listen(
        _userSubscriptions,
        _watch('clubs', 'username', username,
            orderBy: 'user_since', ascending: true), (rows) {
      user.clubs = rows.map((row) => Club.fromMap(row, user)).toList();
      _selectClub();
    });
  }

  /// Chooses the selected club, then follows its mails, favorites and poaching
  void _selectClub() {
    final Club? previous = user.selectedClub;
    final int? idClub = _requestedIdClub ?? user.idDefaultClub;

    Club? selected;
    if (idClub != null && user.clubs.isNotEmpty) {
      selected = user.clubs.firstWhere((club) => club.id == idClub,
          orElse: () => user.clubs.first);
    }
    // An update of the club makes a new object: keep what was already received
    if (selected != null &&
        previous != null &&
        previous.id == selected.id &&
        !identical(previous, selected)) {
      selected
        ..mails = previous.mails
        ..playersFavorite = previous.playersFavorite
        ..playersPoached = previous.playersPoached;
    }
    user.selectedClub = selected;
    for (final club in user.clubs) {
      club.isCurrentlySelected = club.id == selected?.id;
    }

    if (selected?.id == _watchedIdClub) return;
    _watchedIdClub = selected?.id;
    _cancelAll(_clubSubscriptions);
    if (selected == null) return;

    _listen(
        _clubSubscriptions,
        _watch('mails', 'id_club_to', selected.id, orderBy: 'created_at'),
        (rows) => user.selectedClub?.mails = rows.map(Mail.fromMap).toList());
    _listen(
        _clubSubscriptions,
        _watch('players_favorite', 'id_club', selected.id),
        (rows) => user.selectedClub?.playersFavorite =
            rows.map(PlayerFavorite.fromMap).toList());
    _listen(
        _clubSubscriptions,
        _watch('players_poaching', 'id_club', selected.id),
        (rows) => user.selectedClub?.playersPoached =
            rows.map(PlayerPoaching.fromMap).toList());
  }
}
