import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/local/world.dart';
import 'package:ghareeb/data/repository.dart';

void main() {
  late LocalWorld w;
  late String a, b;
  final time = DateTime.utc(2026, 12, 20, 7);
  void act(Json p) => w.mutate({'op': 'daily67', ...p});
  void post() =>
      act({'task': 'post', 'body': 'رجعت لزميلي واعتذرت عن المقاطعة.'});
  List<dynamic> notes() => w.dailyView67()['notes'] as List<dynamic>;
  setUp(() {
    w = LocalWorld.seeded()..clock = time;
    a = w.examples[0];
    b = w.examples[1];
    w.useExample(a);
  });
  test('Only one story for 24 hours, never a permanent post', () {
    final before = w.posts.length;
    post();
    expect(w.posts, hasLength(before));
    expect(post, throwsA(isA<CommunityError>()));
    w = LocalWorld.decode(w.encode())
      ..clock = time.add(const Duration(hours: 23, minutes: 59));
    w.useExample(b);
    expect(notes(), hasLength(1));
    w.clock = time.add(const Duration(hours: 24));
    expect(notes(), isEmpty);
    expect(w.daily67.containsKey(a), isFalse);
  });
  test('Personal controls never change the author or a third person', () {
    post();
    final id = (notes().single as Json)['id'];
    w.useExample(b);
    expect(
      () => act({'task': 'delete', 'id': id}),
      throwsA(isA<CommunityError>()),
    );
    act({'task': 'mute', 'member': a, 'enabled': true});
    expect(notes(), isEmpty);
    w.useExample(w.examples[2]);
    expect(notes(), hasLength(1));
    w.useExample(b);
    act({'task': 'mute', 'member': a, 'enabled': false});
    expect(notes(), hasLength(1));
    w.mutate({'op': 'block', 'member': a, 'enabled': true});
    expect(notes(), isEmpty);
    w.useExample(a);
    act({'task': 'delete', 'id': id});
    expect(notes(), isEmpty);
  });
  test('Followed topics stay personal and survive a restart', () {
    act({'task': 'topic', 'topic': 'work', 'enabled': true});
    act({'task': 'topic', 'topic': 'work', 'enabled': true});
    w = LocalWorld.decode(w.encode());
    expect(w.dailyView67()['topics'], ['work']);
    w.useExample(b);
    expect(w.dailyView67()['topics'], isEmpty);
    expect(
      () => act({'task': 'topic', 'topic': 'bad', 'enabled': true}),
      throwsA(isA<CommunityError>()),
    );
  });
  test('Screen contact info, old sessions and corrupt rows', () {
    expect(
      () => act({'task': 'post', 'body': 'اتصل بي على ٠١٠٠٠٠٠٠٠٠٠'}),
      throwsA(isA<CommunityError>()),
    );
    expect(
      () => act({'task': 'post', 'viewer': b, 'body': 'رسالة من شخص آخر'}),
      throwsA(isA<CommunityError>()),
    );
    w.daily67[a] = {'member': b, 'id': 'wrong'};
    expect(notes(), isEmpty);
  });
}
