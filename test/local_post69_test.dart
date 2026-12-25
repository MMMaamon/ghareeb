import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

class _Scenario {
  final w = LocalWorld.seeded();
  String get owner => w.examples.first;
  String get peer => w.examples[1];
  String get third => w.examples[2];
  String get other => w.examples.last;
  late final String root, first, again, different, own;
  _Scenario() {
    root = send(
      owner,
      'صاحبي طلب منّي فلوس قدّام الشلّة. أقدر أساعده، بس خايف أحرجه. أعمل إيه؟',
    );
    first = send(peer, 'اسأله تحب أعدّي عليك بعد ما نمشي؟', parent: root);
    again = send(
      peer,
      'ولو مستعجل، خدوه على جنب من غير ما حد ياخد باله.',
      parent: root,
    );
    different = send(
      third,
      'حصلي كده. اللي ريّحني إن صاحبي سألني على انفراد أنا محتاج إيه، وساب لي الاختيار.',
      parent: root,
    );
    own = send(
      owner,
      'فعلاً ما سألتوش هو محتاج إيه. هكلّمه لوحده.',
      parent: root,
      to: different,
    );
  }
  String send(String who, String text, {String? parent, String? to}) {
    final id = w.uuid();
    w.useExample(who);
    w.mutate({
      'op': 'publish',
      'kind': parent == null ? 'story' : 'reply',
      'id': id,
      'topic': 'relations',
      'body': text,
      if (parent != null) 'parent': parent,
      if (to != null) 'replyTo': to,
      if (parent == null) 'intent': 'perspective',
    });
    return id;
  }

  void pin(String reply, {String? previous, bool enabled = true}) => w.mutate({
    'op': 'post69',
    'root': root,
    'reply': reply,
    'previous': previous,
    'enabled': enabled,
  });
}

Future<void> _reveal(WidgetTester t, String id) async {
  final target = key(id);
  if (target.evaluate().isEmpty) {
    final scrolls = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    await t.scrollUntilVisible(
      target,
      180,
      scrollable: scrolls.first,
      maxScrolls: 20,
    );
    await t.pumpAndSettle();
  }
  expect(target, findsOneWidget, reason: id);
}

Future<void> _press(WidgetTester t, String id) async {
  await _reveal(t, id);
  final target = key(id);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .45);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadReviewFonts);
  test(
    'Only the opening author can pin a visible answer from another person, and only in that thread',
    () {
      final x = _Scenario();
      expect(() => x.pin(x.own), throwsA(isA<CommunityError>()));
      final unrelated = x.w.posts.values.firstWhere(
        (p) => p['parent_id'] != null && p['parent_id'] != x.root,
      );
      expect(
        () => x.pin(unrelated['id'] as String),
        throwsA(isA<CommunityError>()),
      );
      x.w.useExample(x.third);
      expect(() => x.pin(x.first), throwsA(isA<CommunityError>()));
      x.w.useExample(x.owner);
      x.pin(x.first);
      expect(x.w.snapshot()['post69'], {x.root: x.first});
      x.pin(x.different, previous: x.first);
      expect(
        () => x.pin(x.again, previous: x.first),
        throwsA(isA<CommunityError>()),
      );
      expect(
        () => x.pin(x.first, previous: x.different, enabled: false),
        throwsA(isA<CommunityError>()),
      );
      x.w.useExample(x.other);
      expect(LocalWorld.decode(x.w.encode()).snapshot()['post69'], {
        x.root: x.different,
      });
      x.w.useExample(x.owner);
      x.pin(x.different, previous: x.different, enabled: false);
      expect(x.w.post69, isEmpty);
      expect(x.w.posts.containsKey(x.different), isTrue);
    },
  );
  test(
    'A third-party report only hides the pin for that reader, while a mutual block permanently revokes it',
    () {
      final x = _Scenario();
      x.pin(x.different);
      x.w.useExample(x.other);
      x.w.mutate({'op': 'report', 'post': x.different, 'reason': 'privacy'});
      expect(x.w.snapshot()['post69'], isEmpty);
      x.w.useExample(x.peer);
      expect(x.w.snapshot()['post69'], {x.root: x.different});
      x.w.useExample(x.third);
      for (final enabled in [true, false]) {
        x.w.mutate({'op': 'block', 'member': x.owner, 'enabled': enabled});
        expect(x.w.post69, isEmpty);
      }
    },
  );
  test(
    'Earlier context withdrawal or a damaged reference removes the pin even when the response survives',
    () {
      final x = _Scenario();
      final child = x.send(
        x.third,
        'أنا شايف إن السؤال على انفراد ممكن يفرق معاه.',
        parent: x.root,
        to: x.first,
      );
      x.w.useExample(x.owner);
      x.pin(child);
      final restored = LocalWorld.decode(x.w.encode());
      (restored.post69[x.root] as Json)['written'] = '2001-08-01';
      expect(LocalWorld.decode(restored.encode()).post69, isEmpty);
      x.w.useExample(x.peer);
      x.w.mutate({'op': 'withdraw', 'post': x.first});
      expect(x.w.posts.containsKey(child), isTrue);
      expect(x.w.post69, isEmpty);
      x.w.useExample(x.owner);
      expect(() => x.pin(child), throwsA(isA<CommunityError>()));
    },
  );
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? 'dark' : 'light'}';
    testWidgets(
      'Read a pinned response, restore chronology, privately mention one mutual participant $variant',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = size;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        t.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
        if (captureReview) {
          await t.pumpWidget(const SizedBox.shrink());
          final context = t.element(find.byType(SizedBox));
          await t.runAsync(() async {
            for (var i = 0; i < 8; i++) {
              if (!context.mounted) return;
              await precacheImage(
                AssetImage(PersonaAvatar.characterAsset(i)),
                context,
              );
            }
          });
        }
        SharedPreferences.setMockInitialValues(nameless91);
        final x = _Scenario();
        x.pin(x.different);
        await t.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('review-screen'),
            child: LocalPlayground(nameless: true, temporary: true, world: x.w),
          ),
        );
        await t.pumpAndSettle();
        await _press(t, 'live-open-${x.root}');
        if (size.width < 350) {
          await t.drag(
            find.byType(CustomScrollView).first,
            const Offset(0, -235),
          );
          await t.pumpAndSettle();
        }
        expect(key('pinned69-${x.different}'), findsOneWidget);
        await saveReview(t, 'local-pinned69-$variant');
        await _press(t, 'by-time69');
        // Large text on a small phone leaves this row below the pinned one.
        await _reveal(t, 'live-thread-entry-${x.first}');
        await _press(t, 'live-menu-${x.first}');
        await _press(t, 'pin-menu69-${x.first}');
        await _press(t, 'live-confirm');
        expect(x.w.snapshot()['post69'], {x.root: x.first});
        await _press(t, 'pin69-${x.first}');
        expect(x.w.post69, isEmpty);
        await _press(t, 'live-menu-${x.first}');
        await _press(t, 'pin-menu69-${x.first}');
        await _press(t, 'live-confirm');
        expect(x.w.snapshot()['post69'], {x.root: x.first});
        await _press(t, 'live-thread-back');
        await _press(t, 'live-open-${x.root}');
        await _press(t, 'live-menu-${x.root}');
        await _press(t, 'ways81-${x.root}');
        await _press(t, 'mention-menu69-${x.root}');
        expect(key('opinion-recipient-${x.peer}'), findsOneWidget);
        expect(find.text('شارك في النقاش ده'), findsNothing);
        expect(key('opinion-recipient-${x.third}'), findsNothing);
        await _press(t, 'opinion-recipient-${x.peer}');
        await t.pump(const Duration(seconds: 3));
        await t.pumpAndSettle();
        await saveReview(t, 'local-mention69-$variant');
        await t.enterText(key('mention-search69'), 'nobody');
        await t.pumpAndSettle();
        expect(key('opinion-recipient-${x.peer}'), findsNothing);
        expect(t.widget<FilledButton>(key('opinion-send')).onPressed, isNull);
        await t.enterText(key('mention-search69'), '');
        await t.pumpAndSettle();
        await _press(t, 'opinion-recipient-${x.peer}');
        await _press(t, 'opinion-send');
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump();
        x.w.useExample(x.peer);
        expect(
          (x.w.snapshot()['opinionInvites'] as List).whereType<Json>().where(
            (item) => item['post'] == x.root,
          ),
          hasLength(1),
        );
        x.w.useExample(x.third);
        expect(
          (x.w.snapshot()['opinionInvites'] as List).whereType<Json>().where(
            (item) => item['post'] == x.root,
          ),
          isEmpty,
        );
        expect(t.takeException(), isNull);
      },
    );
  }
}
