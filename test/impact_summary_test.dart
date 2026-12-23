import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/impact/impact.dart';
import 'package:ghareeb/impact/summary.dart';

void main() {
  final now = DateTime.utc(2026, 12, 17, 12);
  const target = ContentRef.post('abc');
  final records = <ImpactRecord>[];
  final authors = <String, String>{};
  setUp(() {
    records.clear();
    authors.clear();
  });

  void add(
    String sender, {
    ContentRef on = target,
    ImpactKind kind = ImpactKind.understood,
    String owner = 'me',
    DateTime? at,
  }) {
    authors[on.key] = owner;
    records.add(
      ImpactRecord(
        senderId: sender,
        target: on,
        kind: kind,
        createdAt: at ?? now,
      ),
    );
  }

  List<ImpactKind> summary([Set<String> excluded = const {}]) =>
      summarizeImpacts(
        records,
        recipientId: 'me',
        now: now,
        visibleAuthors: authors,
        excludedMembers: excluded,
      );

  test('ten replies by one sender are one voice, and cancellations matter', () {
    for (var i = 0; i < 10; i++) {
      add('a', on: ContentRef.reply('r$i'));
    }
    expect(summary(), isEmpty);
    add('b');
    expect(summary(), isEmpty);
    add('c');
    expect(summary(), [ImpactKind.understood]);
    setImpactRecord(
      records,
      senderId: 'c',
      target: target,
      kind: null,
      now: now,
      visibleAuthors: authors,
      excludedMembers: const {},
    );
    expect(summary(), isEmpty);
  });

  test('only visible and eligible reactions to this recipient count', () {
    add('a');
    add('b');
    add('me', on: const ContentRef.reply('mine'));
    add('unrelated', on: const ContentRef.post('other'), owner: 'a');
    expect(summary(), isEmpty);
    const answer = ContentRef.scenario('2026-12-16:me');
    add('c', on: answer);
    expect(summary(), [ImpactKind.understood]);
    for (final member in ['me', 'a', 'b', 'c']) {
      expect(summary({member}), isEmpty);
    }
    authors.remove(answer.key);
    expect(summary(), isEmpty);
  });

  test(
    'rolling window includes exact 30-day boundary and excludes the future',
    () {
      final cutoff = now.subtract(const Duration(days: 30));
      add('a');
      add('b', at: now.toLocal());
      add('c', at: cutoff.subtract(const Duration(microseconds: 1)));
      add('d', at: now.add(const Duration(microseconds: 1)));
      expect(summary(), isEmpty);
      add('e', at: cutoff);
      expect(summary(), [ImpactKind.understood]);
    },
  );

  test('top three use distinct people and stable tie order', () {
    for (final kind in ImpactKind.values.reversed) {
      final count = kind == ImpactKind.relief ? 4 : 3;
      for (var i = 0; i < count; i++) {
        add('member-$i', on: ContentRef.post(kind.name), kind: kind);
      }
    }
    for (var i = 0; i < 5; i++) {
      add('member-0', on: ContentRef.reply('r$i'), kind: ImpactKind.laughter);
    }
    expect(summary(), [
      ImpactKind.relief,
      ImpactKind.understood,
      ImpactKind.perspective,
    ]);
    expect(summary({'member-3'}), [
      ImpactKind.understood,
      ImpactKind.perspective,
      ImpactKind.laughter,
    ]);
  });
}
