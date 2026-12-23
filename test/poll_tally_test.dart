import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/scenarios/poll_tally.dart';

void main() {
  test('Small groups keep counts and never call one person a majority', () {
    final alone = pollTally([1, 0, 0], total: 1, mine: 0);
    expect(alone.standing, PollStanding.first);
    expect(alone.percent, isFalse);
    expect(alone.minority, isFalse);

    final few = pollTally([3, 6, 0], total: 9, mine: 0);
    expect(few.standing, PollStanding.few);
    expect(few.others, 2);
    expect(few.minority, isFalse);
  });

  test('Whole percentages always add up to one hundred', () {
    for (final counts in [
      [100, 120, 90, 90],
      [1, 1, 1],
      [4, 4, 4, 2],
      [1, 998, 1],
      [0, 0, 11],
    ]) {
      final total = counts.fold(0, (a, b) => a + b);
      final shares = pollTally(counts, total: total).shares;
      expect(shares.fold(0, (a, b) => a + b), 100, reason: '$counts');
    }
    expect(pollTally([0, 0], total: 0).shares, [0, 0]);
  });

  test('A different view is named only beside a real majority', () {
    expect(pollTally([20, 80], total: 100, mine: 0).minority, isTrue);
    expect(pollTally([20, 80], total: 100, mine: 1).minority, isFalse);
    expect(pollTally([30, 45, 25], total: 100, mine: 2).minority, isFalse);
    final first = pollTally([1, 19], total: 20, mine: 0);
    expect(first.standing, PollStanding.first);
    expect(first.minority, isTrue);
  });

  test('An owner without an answer sees the results only', () {
    final view = pollTally([5, 7], total: 12);
    expect(view.standing, PollStanding.none);
    expect(view.shares, [42, 58]);
  });
}
