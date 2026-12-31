import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/models/player/transfer/check_bid.dart';
import 'package:opengoalz/models/transfer_bid.dart';

TransferBid bid(int amount, {int idClub = 1}) => TransferBid(
    id: 1,
    createdAt: DateTime(2026),
    amount: amount,
    idClub: idClub,
    idPlayer: 1,
    nameClub: 'FC Test');

void main() {
  test('minimum: the price asked, at least 100, then 1% more', () {
    expect(minimumBid(null, 500), 500);
    expect(minimumBid(null, -500), 500);
    expect(minimumBid(null, 0), 100);
    expect(minimumBid(null, null), 100);
    expect(minimumBid(bid(1050), 1050), 1061);
  });

  test('the highest bidder can use the money of their bid', () {
    expect(cashForBid(bid(900), idClub: 1, cash: 200), 1100);
    expect(cashForBid(bid(900), idClub: 2, cash: 200), 200);
    expect(cashForBid(null, idClub: 1, cash: 200), 200);
  });

  test('says what is wrong with a bid', () {
    ({int? amount, String? error}) check(String text) =>
        checkBid(text, minimum: 100, cash: 500);
    expect(check('100'), (amount: 100, error: null));
    expect(check('500'), (amount: 500, error: null));
    expect(check('').error, 'Please enter a valid bid amount');
    expect(check('ten').error, 'Invalid bid amount');
    expect(check('99').error, 'Bid amount must be at least 100');
    expect(check('501'), (
      amount: null,
      error: 'Insufficient funds to place a bid of 501: 500 available'
    ));
  });
}
