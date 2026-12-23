import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/local/world.dart';

void main() {
  late LocalWorld w;
  late String a, b, c, d;
  final denied = throwsA(isA<CommunityError>());

  void act(String viewer, String action, Json fields) {
    w.useExample(viewer);
    w.mutate({'viewer': viewer, 'op': 'ties67', 'action': action, ...fields});
  }

  Json view(String viewer) {
    w.useExample(viewer);
    return w.snapshot()['ties67'] as Json;
  }

  List<Json> rooms(String viewer) =>
      (view(viewer)['rooms'] as List).cast<Json>();
  Json peer(String viewer, String other) => (view(viewer)['peers'] as List)
      .cast<Json>()
      .singleWhere((row) => row['member'] == other);
  void follow(
    String who,
    String other, {
    bool enabled = true,
    bool block = false,
  }) {
    w.useExample(who);
    w.mutate({
      'viewer': who,
      'op': block ? 'block' : 'follow',
      'enabled': enabled,
      'member': other,
    });
  }

  Json friend(String who, String other) {
    follow(who, other);
    follow(other, who);
    act(who, 'request', {'member': other});
    final id = peer(other, who)['link'];
    act(other, 'accept', {'member': who, 'link': id});
    return {'member': other, 'link': id};
  }

  String make(
    List<Json> people, {
    String mode = 'group',
    String text = 'أسرار المطر',
  }) {
    final id = w.uuid();
    act(a, 'create', {
      'id': id,
      'mode': mode,
      'text': text,
      'audience': people,
    });
    return id;
  }

  Json msg(String room, String body, {String? reply}) => {
    'id': w.uuid(),
    'room': room,
    'body': body,
    if (reply != null) 'reply': reply,
  };

  setUp(() {
    w = LocalWorld.seeded();
    a = w.examples[0];
    b = w.examples[1];
    c = w.examples[2];
    d = w.examples[3];
  });

  test(
    'friendship needs real mutual follows, a request and explicit acceptance from the other end',
    () {
      follow(a, c, enabled: false);
      expect(() => act(a, 'request', {'member': c}), denied);
      act(a, 'request', {'member': b});
      final link = peer(b, a)['link'];
      act(a, 'request', {'member': b});
      expect(view(b)['pending'], 1);
      expect(peer(a, b)['state'], 'sent');
      act(b, 'request', {'member': a});
      expect(peer(b, a)['state'], 'received');
      expect(() => act(a, 'accept', {'member': b, 'link': link}), denied);
      expect(() => act(b, 'accept', {'member': a, 'link': w.uuid()}), denied);
      act(b, 'accept', {'member': a, 'link': link});
      expect(peer(a, b)['state'], 'friend');
      expect(peer(b, a)['state'], 'friend');
      expect(view(b)['pending'], 0);
      expect(jsonEncode(view(c)), isNot(contains(link)));
    },
  );

  test(
    'cancelled request cannot be accepted later; mutual unfollow revokes old access',
    () {
      act(a, 'request', {'member': b});
      final link = peer(b, a)['link'];
      act(a, 'remove', {'member': b, 'link': link});
      expect(() => act(b, 'accept', {'member': a, 'link': link}), denied);
      final enrolled = friend(a, b);
      make([enrolled], mode: 'friends');
      follow(b, a, enabled: false);
      follow(b, a);
      expect(peer(b, a)['state'], 'none');
      expect(rooms(b), isEmpty);
      expect(() => make([enrolled]), denied);
    },
  );

  test(
    'a close selection is private; posting is restricted to the confirmed audience',
    () {
      final edge = friend(a, b);
      final other = friend(a, c);
      expect(() => make([edge], mode: 'close'), denied);
      act(a, 'close', {...edge, 'enabled': true});
      expect(peer(a, b)['close'], true);
      expect(peer(b, a)['close'], false);
      expect(() => make([edge, other], mode: 'close'), denied);
      make([edge], mode: 'close');
      expect(rooms(a).single['mode'], 'close');
      expect(rooms(b).single['mode'], 'friends');
      expect(rooms(b).single, isNot(contains('audience')));
      expect(rooms(c), isEmpty);
      expect(jsonEncode(w.posts), isNot(contains('أسرار المطر')));
      act(a, 'close', {...edge, 'enabled': false});
      act(a, 'close', {...edge, 'enabled': true});
      expect(rooms(b), isEmpty);
    },
  );

  test('invited readers cannot see messages or reply until they join', () {
    final room = make([friend(a, b), friend(a, c)]);
    final line = msg(room, 'فلنحكِ شيئًا مفرحًا');
    act(a, 'send', line);
    act(a, 'send', line);
    expect(view(b)['pending'], 1);
    expect(rooms(b).single, isNot(contains('lines')));
    expect(rooms(d), isEmpty);
    expect(() => act(d, 'join', {'room': room}), denied);
    expect(() => act(c, 'send', msg(room, 'كلام')), denied);
    act(b, 'join', {'room': room});
    expect(rooms(b).single['lines'], hasLength(1));
    final response = msg(
      room,
      'النهارده ساعدت جاري',
      reply: line['id'] as String,
    );
    act(b, 'send', response);
    expect(rooms(a).single['lines'], hasLength(2));
    expect(() => act(b, 'withdraw', line), denied);
    w = LocalWorld.decode(w.encode());
    expect(rooms(b).single['lines'], hasLength(2));
    act(a, 'withdraw', line);
    expect(rooms(b).single['lines'], isEmpty);
    expect(() => act(b, 'send', response), denied);
  });

  test(
    'leaving and blocking clear guest content, replies and group visibility',
    () {
      final room = make([friend(a, b), friend(a, c)]);
      act(b, 'join', {'room': room});
      act(c, 'join', {'room': room});
      final line = msg(room, 'رأيت فراشة جميلة');
      act(b, 'send', line);
      act(c, 'send', msg(room, 'ما أجملها', reply: line['id'] as String));
      follow(b, c, block: true);
      expect(rooms(b), isEmpty);
      expect(rooms(a).single['lines'], isEmpty);
      expect(jsonEncode(rooms(c)), isNot(contains(b)));
      follow(b, c, block: true, enabled: false);
      expect(rooms(b), isEmpty);
      act(c, 'leave', {'room': room});
      expect(rooms(a), isEmpty);
      expect(() => act(b, 'join', {'room': room}), denied);
    },
  );

  test(
    'members may end friendships without changing follows, then start fresh',
    () {
      final old = friend(a, b);
      make([old], mode: 'friends');
      act(b, 'remove', {'member': a, 'link': old['link']});
      expect(peer(a, b)['state'], 'none');
      expect(rooms(b), isEmpty);
      final current = friend(a, b);
      expect(old['link'], isNot(current['link']));
      expect(() => make([old]), denied);
      expect(rooms(b), isEmpty);
    },
  );

  test(
    'message references stay inside their own group; no contact details or viewer spoofing',
    () {
      final edge = friend(a, b);
      final first = make([edge]), second = make([edge]);
      final line = msg(first, 'صباح الخير');
      act(a, 'send', line);
      expect(
        () => act(a, 'send', msg(second, 'أهلا', reply: line['id'] as String)),
        denied,
      );
      expect(() => make([edge], text: 'رقمي ٠١٢٣٤٥٦٧٨٩'), denied);
      expect(
        () => act(a, 'send', msg(second, 'راسلني name@example.com')),
        denied,
      );
      expect(
        () => act(a, 'send', {'viewer': b, ...msg(second, 'hello')}),
        denied,
      );
      expect(rooms(a).first['lines'], isEmpty);
    },
  );

  test(
    'corrupt stored group and removed account cannot expose another private conversation',
    () {
      final room = make([friend(a, b), friend(a, c)]);
      act(b, 'join', {'room': room});
      act(b, 'send', msg(room, 'كنت بسأل على صاحبي'));
      w.removeTies67(b);
      expect(jsonEncode(w.ties67), isNot(contains(b)));
      expect(jsonEncode(w.ties67), isNot(contains('كنت بسأل')));
      final raw = jsonDecode(w.encode()) as Json;
      (raw['ties67'] as Json)['links'] = [
        null,
        23,
        <String, dynamic>{},
        {'from': 'nobody', 'to': c},
      ];
      w = LocalWorld.decode(jsonEncode(raw));
      expect(rooms(a), isEmpty);
      expect(rooms(c), isEmpty);
      raw.remove('ties67');
      w = LocalWorld.decode(jsonEncode(raw));
      expect(w.members, hasLength(4));
      expect(rooms(a), isEmpty);
    },
  );
}
