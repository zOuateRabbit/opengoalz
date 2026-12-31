import 'dart:math';

import 'package:opengoalz/models/transfer_bid.dart';

/// The lowest bid accepted: 1% more than the [highest] one, or the price asked.
/// Same rule as transfers_handle_new_bid in the database
int minimumBid(TransferBid? highest, int? priceAsked) => highest != null
    ? (highest.amount * 1.01).ceil()
    : max(100, (priceAsked ?? 0).abs());

/// What a club can bid: its cash, and its own bid if it has the [highest] one,
/// which is given back when it bids again
int cashForBid(TransferBid? highest,
        {required int idClub, required int cash}) =>
    cash + (highest?.idClub == idClub ? highest!.amount : 0);

/// The amount typed if the bid is possible, or what is wrong
({int? amount, String? error}) checkBid(String text,
    {required int minimum, required int cash}) {
  final amount = int.tryParse(text);
  final error = switch (amount) {
    _ when text.isEmpty => 'Please enter a valid bid amount',
    null => 'Invalid bid amount',
    < 0 => 'Invalid bid amount',
    _ when amount < minimum => 'Bid amount must be at least $minimum',
    _ when amount > cash =>
      'Insufficient funds to place a bid of $amount: $cash available',
    _ => null,
  };
  return (amount: error == null ? amount : null, error: error);
}
