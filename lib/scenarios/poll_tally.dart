/// How the reader's own answer sits among everyone's. A percentage of a
/// handful of people overstates one person, so small groups stay as counts.
enum PollStanding { none, first, few, share }

const pollPercentFrom = 10;

class PollTally {
  const PollTally._(
    this.counts,
    this.shares,
    this.standing, {
    required this.percent,
    this.share = 0,
    this.others = 0,
    this.minority = false,
  });

  final List<int> counts, shares;
  final PollStanding standing;
  final bool percent, minority;

  /// The reader's percentage, and how many other people chose the same.
  final int share, others;
}

PollTally pollTally(List<int> counts, {required int total, int? mine}) {
  final shares = _wholePercents(counts, total);
  final percent = total >= pollPercentFrom;
  if (mine == null || mine < 0 || mine >= counts.length || counts[mine] < 1) {
    return PollTally._(counts, shares, PollStanding.none, percent: percent);
  }
  final others = counts[mine] - 1;
  return PollTally._(
    counts,
    shares,
    others == 0
        ? PollStanding.first
        : percent
        ? PollStanding.share
        : PollStanding.few,
    percent: percent,
    share: shares[mine],
    others: others,
    // Say so only when another answer clearly leads. A close or split vote
    // has no majority to stand apart from.
    minority: percent && counts.any((n) => n * 2 > total && n > counts[mine]),
  );
}

/// Largest remainder rounding, so the displayed values always add up to 100.
List<int> _wholePercents(List<int> counts, int total) {
  if (total <= 0) return List.filled(counts.length, 0);
  final result = [for (final n in counts) n * 100 ~/ total];
  if (_sum(counts) != total) return result;
  final order = [for (var i = 0; i < counts.length; i++) i]
    ..sort((a, b) {
      final rest = (counts[b] * 100 % total).compareTo(counts[a] * 100 % total);
      return rest != 0 ? rest : a.compareTo(b);
    });
  for (final i in order.take(100 - _sum(result))) {
    result[i]++;
  }
  return result;
}

int _sum(List<int> values) => values.fold(0, (a, b) => a + b);
