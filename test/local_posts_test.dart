import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/local/world.dart';

const _story = 'في الاجتماع زميلي اتلخبط وناس بدأت تقاطعه.';
const _comment = 'سيبت له وقت يرتّب كلامه ومقاطعتوش.';
const _check = 'قصدك إنك فضّلت تسمعه الأول؟';
const _response = 'كان محتاج يرجع يكمل فكرته بنفسه.';
const _change = 'بعد ما قريت كلامك سألت قبل ما أتدخل.';
const _proposal = 'هسأله لو عايز يكمل الفكرة معانا.';
const _practice =
    'استنيت لحد ما رجع يشرح.\n\nقدر يقول فكرته كلها من غير مقاطعة.';

Matcher _fails(String code) =>
    throwsA(isA<CommunityError>().having((e) => e.code, 'code', code));

void main() {
  late LocalWorld w;
  late String host, peer, reader;
  setUp(() {
    w = LocalWorld();
    host = w.addMember(1);
    peer = w.addMember(2);
    reader = w.addMember(3);
    w.viewer = host;
  });

  void act(String person, Json payload) {
    w.viewer = person;
    w.mutate({'viewer': person, ...payload});
  }

  String add(
    String person,
    String body, {
    String? id,
    String? parent,
    String? target,
    String? quote,
    String? intent,
    String? kind,
    String topic = 'work',
  }) {
    final key = id ?? w.uuid();
    act(person, {
      'op': 'publish',
      'id': key,
      'kind': kind ?? (parent == null ? 'story' : 'reply'),
      'topic': topic,
      'body': body,
      if (parent != null) 'parent': parent,
      if (target != null) 'replyTo': target,
      if (quote != null) 'quoteId': quote,
      if (intent != null) 'intent': intent,
    });
    return key;
  }

  void withdraw(String person, String post) =>
      act(person, {'op': 'withdraw', 'post': post});
  void unlink(String person, String post) =>
      act(person, {'op': 'unlink', 'post': post});

  test(
    'Local stories, questions and replies accept only the right wire names',
    () {
      for (final label in [
        'listen',
        'advice',
        'perspective',
        'kindness',
        'confession',
        'today',
        'invite',
      ]) {
        final post = add(host, _story, intent: label, kind: 'ask');
        expect(w.posts[post]?['intent'], label);
        for (final style in [
          'ask',
          'disagree',
          'relate',
          'support',
          'rethink',
        ]) {
          final id = add(peer, _comment, parent: post, intent: style);
          expect(w.posts[id], containsPair('author_id', peer));
          expect(w.posts[id], containsPair('parent_id', post));
          expect(w.posts[id], containsPair('intent', style));
        }
      }
      final root = add(host, _story);
      for (final draft in [
        () => add(host, _story, id: 'bad'),
        () => add(peer, _comment, parent: root, intent: 'invite'),
        () => add(peer, _comment, intent: 'moveHear'),
        () => add(peer, _comment, kind: 'reply'),
        () => add(peer, _comment, parent: root, kind: 'story'),
        () => add(peer, _comment, topic: 'profile'),
        () => add(peer, _comment, target: root),
        () => add(peer, _comment, quote: root, intent: 'invite'),
        () => add(peer, _comment, parent: root, quote: root),
        () => add(peer, _comment, parent: root, intent: 'other'),
      ]) {
        expect(draft, _fails('gh_invalid'));
      }
    },
  );

  test(
    'No cross-topic or cross-thread comments, forged authors or credited self-updates',
    () {
      final root = add(host, _story), other = add(host, _story);
      final reply = add(peer, _comment, parent: root);
      final own = add(host, _response, parent: root);
      for (final draft in [
        () => add(peer, _comment, parent: reply),
        () => add(host, _comment, parent: root, target: root),
        () => add(peer, _comment, parent: other, target: reply),
        () => add(peer, _comment, parent: root, topic: 'mind'),
        () => add(peer, _comment, parent: root, intent: 'repaired'),
        () => add(host, _comment, parent: root, target: own, intent: 'tried'),
      ]) {
        expect(draft, _fails('gh_missing'));
      }
      for (final outcome in ['changed', 'tried', 'repaired']) {
        final id = add(
          host,
          _change,
          parent: root,
          target: reply,
          intent: outcome,
        );
        expect(w.posts[id]?['reply_to'], reply);
        expect(w.posts[id]?['author_id'], host);
      }
      final id = w.uuid();
      act(reader, {
        'op': 'publish',
        'kind': 'story',
        'topic': 'life',
        'id': id,
        'body': _change,
        'author_id': host,
        'created_at': 'bad',
      });
      expect(w.posts[id]?['author_id'], reader);
      expect(w.posts[id]?['created_at'], isNot('bad'));
      expect(
        () => w.postAction({'op': 'withdraw', 'viewer': host, 'post': id}),
        _fails('gh_session'),
      );
    },
  );

  test(
    'Targeting a sibling keeps separate suggested steps and strictly later revisions',
    () {
      final root = add(host, _story, intent: 'invite');
      final a = add(peer, _comment, parent: root);
      final b = add(peer, _response, parent: root);
      String propose(String target, String step) =>
          add(reader, _proposal, parent: root, target: target, intent: step);
      final first = propose(a, 'moveHear');
      propose(b, 'moveHear');
      expect(() => propose(a, 'moveHear'), _fails('gh_same_move'));
      final next = propose(a, 'moveTalk');
      final made = DateTime.parse(w.posts[next]!['created_at'] as String);
      expect(
        made.isAfter(DateTime.parse(w.posts[first]!['created_at'] as String)),
        isTrue,
      );
      withdraw(reader, next);
      expect(() => propose(a, 'moveHear'), _fails('gh_same_move'));
      for (final step in [
        'moveHelp',
        'moveBoundary',
        'moveWait',
        'moveOther',
        'moveHear',
      ]) {
        propose(a, step);
      }
      expect(
        () => add(
          host,
          _proposal,
          parent: root,
          target: first,
          intent: 'moveTalk',
        ),
        _fails('gh_missing'),
      );
      final listen = add(host, _story, intent: 'listen');
      expect(
        () => add(reader, _proposal, parent: listen, intent: 'moveHelp'),
        _fails('gh_missing'),
      );
      expect(
        () => add(host, _proposal, parent: root, intent: 'moveHear'),
        _fails('gh_missing'),
      );
    },
  );

  test('Only the addressed speaker can answer an understanding check', () {
    final root = add(host, _story);
    final original = add(peer, _comment, parent: root);
    final check = add(
      reader,
      _check,
      parent: root,
      target: original,
      intent: 'echoCheck',
    );
    expect(
      () => add(
        reader,
        _check,
        parent: root,
        target: original,
        intent: 'echoCheck',
      ),
      _fails('gh_duplicate'),
    );
    expect(
      () => add(
        host,
        _response,
        parent: root,
        target: check,
        intent: 'echoConfirm',
      ),
      _fails('gh_missing'),
    );
    expect(
      () => add(
        peer,
        _comment,
        parent: root,
        target: check,
        intent: 'echoClarify',
      ),
      _fails('gh_missing'),
    );
    final clarified = add(
      peer,
      _response,
      parent: root,
      target: check,
      intent: 'echoClarify',
    );
    expect(
      () => add(
        peer,
        _response,
        parent: root,
        target: check,
        intent: 'echoConfirm',
      ),
      _fails('gh_duplicate'),
    );
    add(
      host,
      _change,
      parent: root,
      target: clarified,
      intent: 'effectPerspective',
    );
    expect(
      () => add(
        host,
        _check,
        parent: root,
        target: clarified,
        intent: 'echoCheck',
      ),
      _fails('gh_missing'),
    );
    withdraw(peer, clarified);
    add(peer, _response, parent: root, target: check, intent: 'echoConfirm');
  });

  test(
    'Public effects use their exact target and never create private reactions',
    () {
      final root = add(host, _story);
      for (final kind in [
        'effectPerspective',
        'effectLaughter',
        'effectSupport',
        'effectRelief',
        'effectUnderstood',
      ]) {
        // These separate replies test reaction targeting. Space them out
        // so a repeated phrase is not treated as a burst of contact.
        w.clock = (w.clock ?? DateTime.now()).add(const Duration(minutes: 2));
        final original = add(peer, _comment, parent: root);
        final effectId = add(
          reader,
          _change,
          parent: root,
          target: original,
          intent: kind,
        );
        expect(w.posts[effectId]?['intent'], kind);
        expect(w.posts[effectId]?['reply_to'], original);
        expect(
          () =>
              add(host, _comment, parent: root, target: effectId, intent: kind),
          _fails('gh_missing'),
        );
        expect(
          () => add(
            reader,
            _change,
            parent: root,
            target: original,
            intent: 'effectRelief',
          ),
          _fails('gh_duplicate'),
        );
        withdraw(reader, effectId);
        add(
          reader,
          _change,
          parent: root,
          target: original,
          intent: 'effectRelief',
        );
      }
      expect(w.impacts, isEmpty);
      expect(
        () => add(host, _change, parent: root, intent: 'effectRelief'),
        _fails('gh_missing'),
      );
    },
  );

  test(
    'An active full chain is required even when a third reader sees a later reply',
    () {
      final root = add(host, _story);
      final original = add(peer, _comment, parent: root);
      final q = add(
        reader,
        _check,
        parent: root,
        target: original,
        intent: 'echoCheck',
      );
      final a = add(
        peer,
        _response,
        parent: root,
        target: q,
        intent: 'echoClarify',
      );
      act(reader, {'op': 'report', 'post': original, 'reason': 'privacy'});
      expect(
        () => add(
          host,
          _change,
          parent: root,
          target: a,
          intent: 'effectSupport',
        ),
        _fails('gh_missing'),
      );
      withdraw(peer, original);
      expect(
        () => add(
          host,
          _change,
          parent: root,
          target: q,
          intent: 'effectPerspective',
        ),
        _fails('gh_missing'),
      );
      expect(() => add(host, _change, quote: q), _fails('gh_missing'));
    },
  );

  test(
    'Linked stories keep the source ID alone and only its author can unlink',
    () {
      final root = add(host, _story);
      final source = add(peer, _comment, parent: root);
      final linked = add(reader, _change, quote: source, topic: 'life');
      expect(w.posts[linked]?['body'], _change);
      expect(w.posts[linked]?['quote_id'], source);
      expect(() => add(host, _comment, quote: linked), _fails('gh_missing'));
      expect(() => add(peer, _change, quote: source), _fails('gh_missing'));
      expect(() => unlink(host, linked), _fails('gh_missing'));
      unlink(peer, linked);
      unlink(peer, linked);
      add(reader, _change, quote: source, topic: 'life', id: linked);
      expect(w.posts[linked]?['quote_hidden'], true);
      expect(w.posts[source]?['body'], _comment);
      expect(w.posts[linked]?['body'], _change);
    },
  );

  test(
    'Practice is tied to a particular suggestion and both paragraphs are screened',
    () {
      final root = add(host, _story);
      final step = add(peer, _proposal, parent: root, intent: 'moveTalk');
      for (final kind in ['didTry', 'didAdjust', 'didRethink']) {
        final id = add(
          peer,
          _practice,
          quote: step,
          intent: kind,
          topic: 'mind',
        );
        expect(w.posts[id]?['quote_id'], step);
        add(reader, _practice, quote: step, intent: kind);
      }
      expect(
        () => add(reader, _practice, quote: root, intent: 'didTry'),
        _fails('gh_missing'),
      );
      expect(
        () => add(reader, _practice, intent: 'didTry'),
        _fails('gh_invalid'),
      );
      for (final body in [
        _comment,
        '$_comment\n\n$_comment',
        '$_change\n\nرد',
        '$_change\n\n\n$_story',
        '$_story\n\n......',
      ]) {
        expect(
          () => add(reader, body, quote: step, intent: 'didTry'),
          _fails('gh_invalid'),
        );
      }
      expect(
        () =>
            add(reader, '$_proposal\n\n$_story', quote: step, intent: 'didTry'),
        _fails('gh_missing'),
      );
      expect(
        () => add(
          reader,
          'المعاد ١٢٣\n\n٤٥٦٧ الصبح',
          quote: step,
          intent: 'didTry',
        ),
        _fails('gh_contact'),
      );
      withdraw(peer, step);
      expect(
        () => add(reader, _practice, quote: step, intent: 'didTry'),
        _fails('gh_missing'),
      );
    },
  );

  test(
    'Only the author can remove a post, deleted IDs cannot be reused or bypass quota',
    () {
      final id = add(host, _story);
      add(host, _story, id: id);
      expect(() => add(host, _change, id: id), _fails('gh_invalid'));
      expect(() => withdraw(peer, id), _fails('gh_missing'));
      act(peer, {'op': 'watch', 'post': id, 'enabled': true});
      act(peer, {'op': 'save', 'post': id, 'enabled': true});
      act(peer, {'op': 'impact', 'post': id, 'kind': 'support'});
      withdraw(host, id);
      withdraw(host, id);
      expect(w.posts.containsKey(id), isFalse);
      expect(w.retiredPosts[id]?.containsKey('body'), isFalse);
      expect(w.watches, isEmpty);
      expect(w.saves, isEmpty);
      expect(w.impacts, isEmpty);
      expect(() => add(host, _story, id: id), _fails('gh_invalid'));
      expect(() => add(reader, _comment, parent: id), _fails('gh_missing'));
      for (var i = 0; i < 44; i++) {
        add(host, _story);
      }
      expect(() => add(host, _story), _fails('gh_limit'));
      add(reader, _story);
    },
  );

  test(
    'Unicode boundaries and publication safety are enforced before inserting the entry',
    () {
      final root = add(host, _story);
      String reply(String text) =>
          add(peer, text, parent: root, intent: 'effectSupport');
      for (final text in [
        'أهلا😀\u200d',
        'أ' * 601,
        '.......',
        'كلام\u0000غير مسموح',
      ]) {
        expect(() => reply(text), _fails('gh_invalid'));
      }
      expect(() => reply('أرسلت على user@example.com'), _fails('gh_contact'));
      expect(() => reply('يا غبي'), _fails('gh_abuse'));
      final id = reply('   أسمعك😀   ');
      expect(w.posts[id]?['body'], 'أسمعك😀');
      final other = add(host, _response);
      add(peer, "${'أ' * 599}😀", parent: other, intent: 'effectSupport');
    },
  );
}
