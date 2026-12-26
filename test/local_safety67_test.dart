import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/local/world.dart';

void main() {
  late LocalWorld w;
  late String a, b, c, d, post;
  final now = DateTime.utc(2026, 12, 20, 9);
  Matcher denied(String code) =>
      throwsA(isA<CommunityError>().having((e) => e.code, 'code', code));
  void act(String actor, String op, Json data) {
    w.useExample(actor);
    w.mutate({'op': op, 'viewer': actor, ...data});
  }

  String publish(String body, {String? parent}) {
    final id = w.uuid();
    w.mutate({
      'op': 'publish',
      'id': id,
      'topic': 'life',
      'kind': parent == null ? 'story' : 'reply',
      'body': body,
      'parent': parent,
    });
    return id;
  }

  void review(String actor, String choice) =>
      act(actor, 'safety67', {'post': post, 'choice': choice});
  void report(String actor, String id) =>
      act(actor, 'report', {'post': id, 'reason': 'privacy'});
  void follow(String actor, String target) =>
      act(actor, 'follow', {'member': target, 'enabled': true});
  List<Json> cases(String actor) {
    w.useExample(actor);
    return ((w.feed()['safety67'] as Json)['cases'] as List).cast<Json>();
  }

  String register() {
    w.leave();
    w.accountAction({
      'op': 'register',
      'username': 'local_offline',
      'password': 'a' * 64,
      'vault': {
        'pub': 'test-key',
        'proof': 'f' * 64,
        'wrapped': 'key-one',
        'backup': 'key-two',
      },
    });
    w.join({'avatar': 6, 'adult': true});
    return w.viewer;
  }

  setUp(() {
    w = LocalWorld()..clock = now;
    a = w.addMember(1);
    b = w.addMember(2);
    c = w.addMember(3);
    d = w.addMember(4);
    w.examples.addAll([a, b, c, d]);
    w.useExample(b);
    post = publish('قبل ما أكتب كلامه سألته ينفع أنشره ولا لأ.');
  });

  test(
    '94 | Saved scenarios and opened notifications are private per persona',
    () {
      void mark(bool on) => act(a, 'safety67', {
        'choice': 'savePlace94',
        'scenario': 'friend',
        'enabled': on,
      });
      Json shelf(String id) {
        w.useExample(id);
        return w.feed()['safety67'] as Json;
      }

      mark(true);
      mark(true);
      act(a, 'safety67', {
        'choice': 'read94',
        'receipt': 'reply/a/2026-12-20T09:00:00Z',
      });
      expect(shelf(a)['places94'], ['friend']);
      expect(shelf(a)['read94'], hasLength(1));
      expect(shelf(b)['places94'], isEmpty);
      expect(shelf(b)['read94'], isEmpty);
      mark(false);
      expect(shelf(a)['places94'], isEmpty);
      expect(
        () => act(a, 'safety67', {
          'choice': 'savePlace94',
          'scenario': 'missing',
          'enabled': true,
        }),
        denied('gh_missing'),
      );
    },
  );

  test(
    'Private bookmarks belong to one viewer and a block clears both lists',
    () {
      void mark(String from, String to) => act(from, 'safety67', {
        'member': to,
        'choice': 'favorite93',
        'enabled': true,
      });
      List<Object?> saved(String id) {
        w.useExample(id);
        return ((w.feed()['safety67'] as Json)['favorites93'] as List)
            .cast<Object?>();
      }

      mark(a, b);
      mark(a, b);
      expect(saved(a), [b]);
      expect(saved(b), isEmpty);
      mark(b, a);
      act(a, 'block', {'member': b, 'enabled': true});
      expect(() => mark(a, b), denied('gh_missing'));
      act(a, 'block', {'member': b, 'enabled': false});
      expect(saved(b), isEmpty);
      expect(saved(a), isEmpty);
    },
  );

  test('reporter can rehearse review only for a reported fictional turn', () {
    expect(() => review(a, 'hide'), denied('gh_missing'));
    report(a, post);
    expect(cases(c), isEmpty);
    expect(cases(b), isEmpty);
    expect(cases(a).single['status'], 'pending');
    expect(cases(a).single.containsKey('body'), isFalse);
    expect(() => review(c, 'pause'), denied('gh_missing'));
    review(a, 'close');
    expect(w.visible(a, post), isFalse);
    expect(w.visible(c, post), isTrue);
    expect(cases(b), isEmpty);
    expect(() => review(a, 'hide'), denied('gh_invalid'));
  });

  test(
    'appeals restore visibility except for reporters and blocked people',
    () {
      w.useExample(d);
      final reply = publish('أنا كمان بعمل كده.', parent: post);
      report(a, post);
      review(a, 'pause');
      w = LocalWorld.decode(w.encode())..clock = now;
      expect(w.visible(c, post), isFalse);
      expect(w.visible(c, reply), isFalse);
      final flagged = cases(b).single;
      expect(flagged['status'], 'hidden');
      expect(jsonEncode(flagged), isNot(contains(a)));
      expect(w.safetyView67()['paused'], isTrue);
      expect(() => publish('مش لازم كل حاجة تتنشر.'), denied('gh_paused'));
      expect(
        () => w.guardSafety67('send', {'enabled': false}),
        denied('gh_paused'),
      );
      expect(() => review(c, 'appeal'), denied('gh_missing'));
      review(b, 'appeal');
      expect(cases(a).single['status'], 'appealed');
      expect(() => review(b, 'restore'), denied('gh_missing'));
      review(a, 'restore');
      expect(w.visible(a, post), isFalse);
      expect(w.visible(c, post), isTrue);
      expect(w.visible(c, reply), isTrue);
      w.useExample(b);
      expect(w.safetyView67()['paused'], isFalse);
      publish('استنيت لما يوافق وبعدين نشرتها.');
    },
  );

  test(
    'an upheld pause expires without automatically republishing the turn',
    () {
      report(a, post);
      review(a, 'pause');
      review(b, 'appeal');
      review(a, 'keep');
      w.useExample(b);
      w.clock = now.add(const Duration(days: 1));
      publish('بعد كده هاستأذن قبل نشر الكلام.');
      expect(w.visible(c, post), isFalse);
      expect(() => review(b, 'appeal'), denied('gh_missing'));
    },
  );

  test(
    'no local protected account or mailbox content enters reviewer queue',
    () {
      final owner = register();
      final own = publish('أنا مسجل بكلمة سر ومش شخصية قابلة للتبديل.');
      w.messages.add({
        'actor': owner,
        'member': b,
        'box': 'secret',
        'reason': 'spam',
      });
      report(a, own);
      expect(cases(a), isEmpty);
      expect(
        () => act(a, 'safety67', {'choice': 'hide', 'post': own}),
        denied('gh_missing'),
      );
      expect(w.visible(b, own), isTrue);
      expect(jsonEncode(w.safetyView67()), isNot(contains('secret')));
    },
  );

  test(
    'deletion rechecks identity and proof and leaves other accounts intact',
    () {
      final user = register();
      final id = publish('محتوى الحساب المؤقت.');
      w.mutate({'op': 'follow', 'member': a, 'enabled': true});
      w.messages.add({'actor': user, 'member': b, 'box': 'secret'});
      w.daily67[user] = {'member': user};
      expect(() => w.eraseOwnLocal67(user, 'b' * 64), denied('gh_login'));
      expect(() => w.eraseOwnLocal67(c, 'a' * 64), denied('gh_login'));
      expect(w.members.containsKey(user), isTrue);
      w.eraseOwnLocal67(user, 'a' * 64);
      expect(w.viewer, isEmpty);
      expect(w.encode(), isNot(contains(user)));
      expect(w.encode(), isNot(contains('local_offline')));
      expect(w.encode(), isNot(contains('secret')));
      expect(w.posts.containsKey(id), isFalse);
      expect(w.posts.containsKey(post), isTrue);
      w = LocalWorld.decode(w.encode());
      w.useExample(a);
      expect(() => w.eraseOwnLocal67(a, 'a' * 64), denied('gh_login'));
    },
  );

  test(
    'invitations and new follows honour individual opt-out after reload',
    () {
      follow(a, c);
      follow(c, a);
      act(a, 'inviteOpinion', {'member': c, 'post': post, 'enabled': true});
      act(c, 'safety67', {'choice': 'followers', 'enabled': true});
      act(c, 'safety67', {'choice': 'invites', 'enabled': true});
      w = LocalWorld.decode(w.encode());
      expect(w.feed()['opinionInvites'], isEmpty);
      expect(w.mutual(a, c), isTrue);
      expect(() => follow(d, c.toUpperCase()), denied('gh_forbidden'));
      expect(
        () => act(a, 'inviteOpinion', {
          'member': c,
          'post': post,
          'enabled': true,
        }),
        denied('gh_missing'),
      );
      act(c, 'safety67', {'choice': 'invites', 'enabled': false});
      expect(w.feed()['opinionInvites'], isEmpty);
      act(c, 'safety67', {'choice': 'followers', 'enabled': false});
      follow(d, c);
    },
  );

  test('limits repeated replies without muting different participants', () {
    w.useExample(a);
    String say() => publish('طب ما ترد عليا.', parent: post);
    for (int i = 0; i < 3; i++) {
      say();
    }
    expect(say, denied('gh_slow'));
    w.useExample(c);
    say();
    w.useExample(a);
    w.clock = now.add(const Duration(minutes: 2));
    say();
  });

  test('malformed decision cannot suppress unreported content', () {
    w.safety67['case:$post'] = {
      'post': post,
      'status': 'hidden',
      'speaker': b,
      'reviewer': a,
      'until': now.millisecondsSinceEpoch + 1,
      'report': 'bad-id',
      'written': w.posts[post]!['created_at'],
    };
    expect(w.visible(b, post), isTrue);
    expect(w.safetyView67()['paused'], isFalse);
  });
}
