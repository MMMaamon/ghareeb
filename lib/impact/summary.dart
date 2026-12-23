import 'impact.dart';

/// Only return meanings, never their frequencies or the identities behind them.
/// Exclude suspended members and both directions of a block at read time.
List<ImpactKind> summarizeImpacts(
  Iterable<ImpactRecord> records, {
  required String recipientId,
  required DateTime now,
  required Map<String, String> visibleAuthors,
  required Set<String> excludedMembers,
}) {
  if (excludedMembers.contains(recipientId)) return const [];
  final cutoff = now.toUtc().subtract(const Duration(days: 30));
  final senders = <ImpactKind, Set<String>>{};
  for (final record in records) {
    if (record.senderId == recipientId ||
        excludedMembers.contains(record.senderId) ||
        record.createdAt.isBefore(cutoff) ||
        record.createdAt.isAfter(now) ||
        visibleAuthors[record.target.key] != recipientId) {
      continue;
    }
    (senders[record.kind] ??= {}).add(record.senderId);
  }
  final qualified = senders.keys.where((k) => senders[k]!.length >= 3).toList()
    ..sort((a, b) {
      final count = senders[b]!.length.compareTo(senders[a]!.length);
      return count != 0 ? count : a.index.compareTo(b.index);
    });
  return qualified.take(3).toList(growable: false);
}
