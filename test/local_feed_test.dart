import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/impact/impact.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';

void main() {
  late LocalWorld world;
  late String host, peer, writer, reader, root;
  void act(String who, String op, [Json params = const {}]) {
    world.viewer = who;
    world.mutate({'op': op, 'viewer': who, ...params});
  }

  String post(
    String who,
    String body, {
    String? parent,
    String? reply,
    String? intent,
    String? quote,
  }) {
    final id = world.uuid();
    act(who, 'publish', {
      'id': id,
      'kind': parent == null ? 'story' : 'reply',
      'topic': 'work',
      'body': body,
      if (parent != null) 'parent': parent,
      if (reply != null) 'replyTo': reply,
      if (intent != null) 'intent': intent,
      if (quote != null) 'quoteId': quote,
    });
    return id;
  }

  Json snapshot(String who) {
    world.viewer = who;
    return world.feed();
  }

  LiveState view(String who) => LiveState.fromJson(snapshot(who));
  Json? notice(String who, String id) =>
      view(who).activity.where((row) => row['id'] == id).firstOrNull;
  void watch(String who) => act(who, 'watch', {'post': root, 'enabled': true});
  void block(String who, String other) =>
      act(who, 'block', {'member': other, 'enabled': true});
  void report(String who, String id) =>
      act(who, 'report', {'post': id, 'reason': 'privacy'});

  setUp(() {
    world = LocalWorld();
    host = world.addMember(0);
    peer = world.addMember(1);
    writer = world.addMember(2);
    reader = world.addMember(3);
    root = post(
      host,
      'زميلنا كان بيحاول يشرح فكرته والفريق قاطعه.',
      intent: 'invite',
    );
  });

  test('No profile, private state or feed belongs to a missing session', () {
    expect(snapshot(''), {'signedIn': false});
    expect(() => snapshot(world.uuid()), throwsA(isA<CommunityError>()));
    world.members[peer]!['localKey'] = 'unlisted';
    world.posts[root]!['reporter'] = 'unlisted';
    final data = snapshot(host);
    expect(jsonEncode(data), isNot(contains('unlisted')));
    (data['me'] as Json)['avatar'] = 7;
    (data['posts'] as List<Json>).single['body'] = 'changed';
    expect(view(host).me!.avatar, 0);
    expect(view(host).board!.entries[root]!.body, isNot('changed'));
  });

  test(
    'Follow, mutual contact, saved words and seen markers belong to the right viewer',
    () {
      act(peer, 'follow', {'member': host, 'enabled': true});
      act(peer, 'save', {'post': root, 'enabled': true});
      expect(view(host).activity.single['kind'], 'follow');
      expect(view(host).activity.single['actor'], peer);
      expect(view(host).saved, isEmpty);
      expect(view(peer).saved, {root});
      expect(view(peer).following, {host});
      expect(view(peer).mutual, isEmpty);
      act(host, 'seen');
      final seen = view(host);
      expect(seen.unread(seen.activity.single), isFalse);
      expect(view(peer).seenAt, isNull);
      act(host, 'follow', {'member': peer, 'enabled': true});
      expect(view(host).mutual, {peer});
      expect(view(peer).mutual, {host});
      block(host, peer);
      expect(view(host).board!.blocked.single.id, peer);
      expect(view(peer).board!.blocked, isEmpty);
      expect(view(peer).board!.members, isNot(contains(host)));
      expect(view(peer).saved, isEmpty);
      expect(view(peer).mutual, isEmpty);
      expect(view(host).activity, isEmpty);
    },
  );

  test(
    'An unread conversation contributes a flag without any message data',
    () {
      act(peer, 'follow', {'member': host, 'enabled': true});
      act(host, 'follow', {'member': peer, 'enabled': true});
      world.publicKeys[host] = 'host-test-public-key';
      world.publicKeys[peer] = 'peer-test-public-key';
      final channel = world.direct(peer)['channel'] as String;
      final id = world.uuid();
      final box = 'fa' * 50;
      world.direct(
        peer,
        write: {
          'op': 'send',
          'id': id,
          'viewer': host,
          'member': peer,
          'channel': channel,
          'box': box,
        },
      );
      expect(view(peer).hasUnreadDirect, isTrue);
      expect(view(host).hasUnreadDirect, isFalse);
      expect(view(reader).hasUnreadDirect, isFalse);
      final data = jsonEncode(snapshot(peer));
      for (final private in [channel, id, box, 'host-test-public-key']) {
        expect(data, isNot(contains(private)));
      }
      world.direct(
        host,
        write: {'op': 'seen', 'viewer': peer, 'member': host, 'id': id},
      );
      expect(view(peer).hasUnreadDirect, isFalse);
    },
  );

  test(
    'Watermark ignores earlier replies and prefers a single direct or outcome notice',
    () {
      final before = post(peer, 'ممكن نسمع الاقتراح كامل الأول؟', parent: root);
      watch(reader);
      watch(peer);
      final after = post(
        writer,
        'رجعت سألت زميلي في وقت تاني.',
        parent: root,
        reply: before,
      );
      final tried = post(
        host,
        'طلبت منهم يستنوا لحد ما يشرح.',
        parent: root,
        reply: before,
        intent: 'tried',
      );
      watch(reader);
      expect(view(reader).watched, {root});
      expect(notice(reader, before), isNull);
      expect(notice(reader, after)?['kind'], 'watch');
      expect(notice(peer, after)?['kind'], 'reply');
      expect(notice(reader, tried)?['kind'], 'update');
      expect(notice(peer, tried)?['kind'], 'update');
      expect(notice(host, tried), isNull);
      expect(notice(host, after), isNull);
      expect(view(host).board!.entries[root]!.hasPeerReply, isTrue);
      expect(view(reader).activity.map((a) => a['id']), [tried, after]);
      act(reader, 'watch', {'post': root, 'enabled': false});
      expect(view(reader).activity, isEmpty);
      watch(reader);
      expect(view(reader).activity, isEmpty);
    },
  );

  test(
    'Reactions and thanks are private, even on a watched third-party discussion',
    () {
      final target = post(peer, 'كنت هسمع الأول.', parent: root);
      watch(reader);
      act(writer, 'impact', {'post': target, 'kind': 'support'});
      final incoming = view(peer).activity.single;
      final id = incoming['id'] as String;
      expect(incoming['kind'], 'impact');
      expect(incoming['actor'], writer);
      expect(incoming['thanked'], isFalse);
      expect(snapshot(peer)['impact_summary'], ['support']);
      act(peer, 'thank', {'impact': id, 'enabled': true});
      expect(notice(peer, id)?['thanked'], isTrue);
      expect(notice(writer, id)?['kind'], 'thanks');
      expect(view(writer).board!.myImpacts, {
        'reply:$target': ImpactKind.support,
      });
      for (final person in [reader, host]) {
        expect(notice(person, id), isNull);
        expect(snapshot(person)['my_impacts'], isEmpty);
        expect(snapshot(person)['impact_summary'], isEmpty);
        expect(jsonEncode(snapshot(person)), isNot(contains(id)));
      }
      report(writer, root);
      expect(notice(peer, id), isNull);
      expect(view(peer).board!.impactSummary, isEmpty);
      expect(view(writer).board!.myImpacts, isEmpty);
      expect(view(writer).board!.entries, isEmpty);
    },
  );

  test(
    'A severed check and its answer cannot reassign their effect to the host or watcher',
    () {
      final target = post(peer, 'الأهم عندي أسيب للمتكلم راحته.', parent: root);
      final sibling = post(peer, 'والوقت كمان بيفرق في اختياري.', parent: root);
      watch(reader);
      final check = post(
        writer,
        'تقصد إننا منقاطعوش خالص؟',
        parent: root,
        reply: target,
        intent: 'echoCheck',
      );
      final answer = post(
        peer,
        'أقصد نستنى لحد ما يخلص فكرته.',
        parent: root,
        reply: check,
        intent: 'echoClarify',
      );
      final effect = post(
        host,
        'كلامك خلاني أستنى قبل ما أتكلم.',
        parent: root,
        reply: answer,
        intent: 'effectPerspective',
      );
      expect(notice(peer, check)?['kind'], 'reply');
      expect(notice(writer, answer)?['kind'], 'reply');
      expect(notice(peer, effect)?['kind'], 'reply');
      expect(notice(reader, effect)?['kind'], 'watch');
      expect(view(reader).board!.entries[effect]!.replyTo, answer);
      act(peer, 'withdraw', {'post': target});
      final state = view(reader);
      expect(state.board!.entries, contains(sibling));
      for (final id in [check, answer, effect]) {
        final entry = state.board!.entries[id]!;
        expect(entry.replyTo, isNull);
        expect(entry.replyTargetUnavailable, isTrue);
        expect(notice(reader, id), isNull);
        expect(notice(host, id), isNull);
      }
      expect(jsonEncode(snapshot(reader)), isNot(contains(target)));
    },
  );

  test(
    'An independent reader sees the words but no public effect link across a block',
    () {
      watch(reader);
      final effect = post(
        peer,
        'شجعتني أطلب وقت أكمل فيه كلامي.',
        parent: root,
        intent: 'effectSupport',
      );
      expect(notice(host, effect)?['kind'], 'reply');
      expect(notice(reader, effect)?['kind'], 'watch');
      block(peer, host);
      final state = view(reader);
      expect(state.board!.entries, contains(root));
      expect(state.board!.entries[effect]!.replyTargetUnavailable, isTrue);
      expect(notice(reader, effect), isNull);
      expect(view(host).board!.entries, isNot(contains(effect)));
    },
  );

  test(
    'Quote attribution can be permanently withdrawn while each story keeps its own text',
    () {
      final original = post(
        peer,
        'كل واحد في الفريق عنده فرصة يشرح.',
        parent: root,
      );
      final quote = post(
        writer,
        'في المرة اللي فاتت وزعنا الوقت بالتساوي.',
        quote: original,
      );
      expect(notice(peer, quote)?['kind'], 'quote');
      expect(view(reader).board!.entries[quote]!.quoteId, original);
      act(peer, 'unlink', {'post': quote});
      expect(notice(peer, quote), isNull);
      final board = view(reader).board!;
      expect(board.entries, contains(original));
      expect(board.entries[quote]!.quoteId, isNull);
      expect(board.entries[quote]!.quoteUnavailable, isTrue);
      expect(board.entries[quote]!.body, contains('بالتساوي'));
    },
  );

  test(
    'A practice cannot silently reconnect to a reported target or a different move',
    () {
      final addressed = post(host, 'ممكن ننظم وقت الكلام أحسن.', parent: root);
      final move = post(
        peer,
        'هسأل لو محتاج دقيقة زيادة.',
        parent: root,
        reply: addressed,
        intent: 'moveHear',
      );
      post(
        peer,
        'هساعده يرتب النقط اللي عايزها.',
        parent: root,
        reply: addressed,
        intent: 'moveHelp',
      );
      final practice = post(
        writer,
        'سألته لو محتاج دقيقة كمان.\n\nكمّل كلامه وعرض اقتراحه.',
        quote: move,
        intent: 'didTry',
      );
      expect(view(reader).board!.entries[practice]!.quoteId, move);
      expect(notice(peer, practice)?['kind'], 'quote');
      report(writer, addressed);
      expect(view(reader).board!.entries[practice]!.quoteUnavailable, isTrue);
      expect(view(writer).board!.entries[move]!.replyTargetUnavailable, isTrue);
      expect(notice(peer, practice), isNull);
    },
  );

  test(
    'Activity is most recent first and bounded without dropping the visible discussion',
    () {
      final ids = [
        for (var i = 0; i < 84; i++)
          post(peer, 'ده اقتراحي في الموضوع رقم $i.', parent: root),
      ];
      final state = view(host);
      expect(state.activity.map((a) => a['id']), ids.reversed.take(80));
      expect(state.board!.replies[root], hasLength(84));
      act(host, 'withdraw', {'post': root});
      expect(view(peer).board!.entries, isEmpty);
      expect(view(host).activity, isEmpty);
    },
  );
}
