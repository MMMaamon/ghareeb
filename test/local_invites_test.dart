import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/local/world.dart';

void main() {
  late LocalWorld world;
  late String a, b, host, writer, root, first, nested;
  final missing = throwsA(
    isA<CommunityError>().having((e) => e.code, 'code', 'gh_missing'),
  );
  final invalid = throwsA(
    isA<CommunityError>().having((e) => e.code, 'code', 'gh_invalid'),
  );

  void act(String person, Json data) {
    world.useExample(person);
    world.mutate({'viewer': person, ...data});
  }

  String say(
    String who,
    String text, {
    String? parent,
    String? reply,
    String? quote,
    String? intent,
  }) {
    final id = world.uuid();
    act(who, {
      'op': 'publish',
      'id': id,
      'topic': 'life',
      'kind': parent == null ? 'story' : 'reply',
      'parent': parent,
      'replyTo': reply,
      'quoteId': quote,
      'intent': intent,
      'body': text,
    });
    return id;
  }

  void edge(String actor, String member, {bool block = false, bool on = true}) {
    act(actor, {
      'op': block ? 'block' : 'follow',
      'member': member,
      'enabled': on,
    });
  }

  void invite(String id, {bool on = true}) =>
      act(a, {'op': 'inviteOpinion', 'member': b, 'post': id, 'enabled': on});
  void dismiss(String who, Object? id) =>
      act(who, {'op': 'dismissOpinion', 'id': id});
  Json snapshot(String person) {
    world.useExample(person);
    return world.feed();
  }

  List<Json> invites(String person) =>
      (snapshot(person)['opinionInvites'] as List).cast<Json>();
  List<Json> alerts(String person) => (snapshot(person)['activity'] as List)
      .cast<Json>()
      .where((e) => e['kind'] == 'opinion')
      .toList();
  void gone() {
    for (final person in world.examples) {
      expect(invites(person), isEmpty);
      expect(alerts(person), isEmpty);
    }
  }

  setUp(() {
    world = LocalWorld()..clock = DateTime.utc(2026, 12, 20);
    a = world.addMember(0);
    b = world.addMember(1);
    host = world.addMember(2);
    writer = world.addMember(3);
    world.examples.addAll([a, b, host, writer]);
    edge(a, b);
    edge(b, a);
    root = say(host, 'معزوم على خروجة أغلى من ميزانيتي، أعمل إيه؟');
    first = say(writer, 'اختار مكان سعره مناسب واقترحه عليهم.', parent: root);
    nested = say(
      host,
      'جربت أقول لهم نتقابل في البيت.',
      parent: root,
      reply: first,
    );
  });
  test(
    'Only a mutual contact gets the private reference and exact turn alert',
    () {
      act(a, {'op': 'watch', 'enabled': true, 'post': root});
      act(writer, {'op': 'watch', 'enabled': true, 'post': root});
      final before = snapshot(host);
      final oldWriter = snapshot(writer);
      act(a, {
        'op': 'inviteOpinion',
        'post': nested,
        'member': b,
        'enabled': true,
        'body': 'do not persist',
        'actor': writer,
        'id': root,
      });
      final row = invites(a).single;
      expect(row.keys.toSet(), {'id', 'post', 'member', 'created_at', 'actor'});
      expect(row['actor'], a);
      expect(row['member'], b);
      expect(row['post'], nested);
      expect(row['id'], isNot(root));
      expect(invites(b).single, row);
      expect(alerts(b).single, {
        'id': row['id'],
        'post': nested,
        'actor': a,
        'created_at': row['created_at'],
        'kind': 'opinion',
      });
      expect(alerts(a), isEmpty);
      expect(snapshot(host), before);
      expect(snapshot(writer), oldWriter);
      expect(world.encode(), isNot(contains('do not persist')));
      expect(world.posts, hasLength(3));
    },
  );
  test(
    'A sender can ask about their own post and separately about its reply',
    () {
      final own = say(a, 'لما اتأخر عليّ قلقت عليه واتصلت بيه.');
      final reply = say(writer, 'كنت هتسيب له رسالة لو مردش؟', parent: own);
      invite(own);
      invite(reply);
      expect(alerts(b).map((e) => e['post']), [reply, own]);
      invite(own, on: false);
      expect(alerts(b).single['post'], reply);
      expect(invites(a).single['post'], reply);
    },
  );
  test('Sending twice and re-enabling do not create a fresh notification', () {
    invite(first);
    final original = alerts(b).single;
    act(b, {'op': 'seen'});
    invite(first);
    invite(first);
    expect(alerts(b).single, original);
    invite(first, on: false);
    invite(first, on: false);
    gone();
    invite(first);
    expect(alerts(b).single, original);
    expect(
      (snapshot(b)['seenAt'] as String).compareTo(
        original['created_at'] as String,
      ),
      isPositive,
    );
  });
  test(
    'Dismissal is silent and persists after retry, cancellation and refresh',
    () {
      invite(first);
      final before = snapshot(a);
      final id = invites(b).single['id'];
      for (final who in [a, host, writer]) {
        expect(() => dismiss(who, id), missing);
      }
      dismiss(b, id);
      dismiss(b, id);
      expect(invites(b), isEmpty);
      expect(alerts(b), isEmpty);
      expect(snapshot(a), before);
      world = LocalWorld.decode(world.encode());
      invite(first);
      invite(first, on: false);
      invite(first);
      expect(alerts(b), isEmpty);
      expect(snapshot(a), before);
      edge(a, b, on: false);
      edge(a, b);
      invite(first);
      expect(alerts(b), isEmpty);
      expect(invites(a), hasLength(1));
    },
  );
  test(
    'Reject wrong viewer, self, non-mutual, author and malformed inputs',
    () {
      final data = {
        'op': 'inviteOpinion',
        'post': first,
        'member': b,
        'enabled': true,
      };
      expect(
        () => act(a, {...data, 'viewer': writer}),
        throwsA(isA<CommunityError>()),
      );
      expect(() => act(a, {...data, 'member': a}), invalid);
      expect(() => act(a, {...data, 'member': host}), missing);
      expect(() => act(a, {...data, 'member': 'bad'}), invalid);
      expect(() => act(a, {...data, 'enabled': 'true'}), invalid);
      expect(() => dismiss(a, 'bad'), invalid);
      final theirs = say(b, 'ممكن نجرّب فكرة جديدة؟');
      expect(() => invite(theirs), missing);
      edge(b, a, on: false);
      expect(() => invite(first), missing);
      gone();
    },
  );
  test('No invitation on a listen-only source or any response under it', () {
    final gentle = say(
      host,
      'محتاج أتكلم شوية من غير نصيحة.',
      intent: 'listen',
    );
    final reply = say(writer, 'أنا سامعك، خد وقتك.', parent: gentle);
    expect(() => invite(gentle), missing);
    expect(() => invite(reply), missing);
    gone();
  });
  test(
    'An unfollow from either side or a new mutual channel retires the old invitation',
    () {
      for (final (from, to) in [(a, b), (b, a)]) {
        invite(first);
        expect(alerts(b), hasLength(1));
        edge(from, to, on: false);
        gone();
        edge(from, to);
        gone();
      }
    },
  );
  test(
    'A block in a nested conversation revokes the link even after unblocking',
    () {
      invite(nested);
      edge(b, writer, block: true);
      gone();
      expect(() => invite(nested), missing);
      edge(b, writer, block: true, on: false);
      gone();
      world = LocalWorld.decode(world.encode());
      gone();
    },
  );
  test(
    'A report by either participant on a direct ancestor revokes the suggestion',
    () {
      invite(nested);
      act(b, {'op': 'report', 'post': first, 'reason': 'privacy'});
      gone();
      expect(() => invite(nested), missing);
      invite(root);
      act(a, {'op': 'report', 'post': root, 'reason': 'privacy'});
      gone();
    },
  );
  test('A removed target or ancestor never redirects to the root', () {
    invite(nested);
    invite(first);
    act(writer, {'op': 'withdraw', 'post': first});
    gone();
    expect(() => invite(first), missing);
    expect(() => invite(nested), missing);
    expect(world.posts.containsKey(root), isTrue);
  });
  test(
    'Quoted replies must retain their entire source chain for both people',
    () {
      final second = say(
        writer,
        'صاحبي مرّ بحاجة شبه كده واتفقنا على خروجة أرخص.',
        quote: nested,
      );
      final end = say(host, 'فعلاً دي فكرة ممكن تنفع معانا.', parent: second);
      invite(end);
      expect(alerts(b).single['post'], end);
      act(host, {'op': 'unlink', 'post': second});
      gone();
      expect(() => invite(end), missing);
    },
  );
  test(
    'Malformed, stale and duplicated local records cannot leak or replace an invitation',
    () {
      invite(first);
      final original = alerts(b).single;
      final data = jsonDecode(world.encode()) as Json;
      final row = (data['opinionInvites'] as List).single as Json;
      data['opinionInvites'] = [
        null,
        'bad',
        {...row, 'post': nested},
        {...row, 'created_at': 'bad'},
        {...row, 'member': writer},
        {...row, 'dismissed': 'false'},
        {...row, 'extra': 'untrusted content'},
        row,
      ];
      world = LocalWorld.decode(jsonEncode(data));
      expect(alerts(b).single, original);
      expect(world.encode(), isNot(contains('untrusted content')));
      expect(invites(writer), isEmpty);
      expect(invites(host), isEmpty);
      final stale = jsonDecode(world.encode()) as Json;
      ((stale['opinionInvites'] as List).first as Json)['channel'] = 'retired';
      world = LocalWorld.decode(jsonEncode(stale));
      gone();
    },
  );
  test(
    'Legacy tabs retain existing posts, follow state and no fabricated invitations',
    () {
      final data = jsonDecode(world.encode()) as Json;
      data.remove('opinionInvites');
      world = LocalWorld.decode(jsonEncode(data));
      gone();
      expect(world.posts, hasLength(3));
      expect(world.mutual(a, b), isTrue);
      invite(nested);
      expect(alerts(b).single['post'], nested);
    },
  );
}
