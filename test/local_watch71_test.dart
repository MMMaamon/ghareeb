import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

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
}

Future<void> _press(WidgetTester t, String id) async {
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
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .45);
    await t.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await t.tap(target);
  await t.pumpAndSettle();
}

void _watch(LocalWorld w, String post, {bool enabled = true, bool? mute}) =>
    w.mutate({
      'op': 'watch71',
      'post': post,
      'enabled': mute ?? enabled,
      if (mute != null) 'choice': 'mute',
    });
LiveState _live(LocalWorld w) => LiveState.fromJson(w.feed());
List<Json> _events(LocalWorld w) =>
    _live(w).activity.where((e) => e['kind'] == 'branch71').toList();

void main() {
  setUpAll(loadReviewFonts);
  test(
    'Watch exact branch only, nearest watch wins, no duplicate personal or whole-thread notices',
    () {
      final x = _Scenario();
      final old = x.send(
        x.third,
        'كنت بسأله الأول إيه اللي محتاجه.',
        parent: x.root,
        to: x.first,
      );
      x.w.useExample(x.owner);
      expect(() => _watch(x.w, x.root), throwsA(isA<CommunityError>()));
      _watch(x.w, x.first);
      final id = x.send(
        x.third,
        'لو رفض مش هضغط عليه.',
        parent: x.root,
        to: x.first,
      );
      x.send(
        x.third,
        'هسأله إذا كان عنده حل تاني.',
        parent: x.root,
        to: x.again,
      );
      final own = x.send(x.owner, 'هجرب كلامك بكرة.', parent: x.root, to: id);
      final direct = x.send(
        x.peer,
        'خبرنا لو ده نفع معاك.',
        parent: x.root,
        to: own,
      );
      x.w.useExample(x.owner);
      _watch(x.w, x.first);
      _watch(x.w, id);
      final more = x.send(
        x.peer,
        'المهم يبقى ليه الاختيار.',
        parent: x.root,
        to: id,
      );
      x.w.useExample(x.owner);
      final w = x.w;
      expect(_events(w).map((e) => e['post']), [more, id]);
      expect(_events(w).first['branch'], id);
      expect(
        _live(w).activity.singleWhere((e) => e['post'] == direct)['kind'],
        'reply',
      );
      expect(_live(w).activity.where((e) => e['post'] == old), isEmpty);
      final restore = LocalWorld.decode(w.encode());
      restore.useExample(x.owner);
      expect(_events(restore), _events(w));
      final legacy = jsonDecode(w.encode()) as Json;
      legacy.remove('watch71');
      expect(LocalWorld.decode(jsonEncode(legacy)).watch71, isEmpty);
      w.mutate({'op': 'watch', 'post': x.root, 'enabled': true});
      final watched = x.send(
        x.third,
        'أنا كمان هستنى رده.',
        parent: x.root,
        to: more,
      );
      w.useExample(x.owner);
      expect(
        _live(w).activity.singleWhere((e) => e['post'] == watched)['kind'],
        'watch',
      );
      _watch(w, x.first, enabled: false);
      _watch(w, id, enabled: false);
      expect(_events(w), isEmpty);
      expect(_live(w).watched, contains(x.root));
    },
  );
  test(
    'Two local sessions, mute without old badges, stale tab, report and block',
    () {
      final (a, b) = LocalWorld.pair69();
      final root = b.uuid(), first = b.uuid();
      void send(String id, String text, {String? parent, String? to}) =>
          b.mutate({
            'op': 'publish',
            'id': id,
            'topic': 'relations',
            'body': text,
            'kind': parent == null ? 'story' : 'reply',
            if (parent == null) 'intent': 'perspective',
            if (parent != null) 'parent': parent,
            if (to != null) 'replyTo': to,
          });
      send(root, 'اتأخرت على صاحبي فقرر يمشي واتضايقت منه.');
      send(first, 'فكرت إن أنا اتأخرت وده مش ذنبه.', parent: root);
      _watch(a, first);
      expect(_live(b).watch71, isEmpty);
      final stamp = _live(a).watch71[first]!['changed'];
      send(b.uuid(), 'اتصلت بيه واعتذرت له.', parent: root, to: first);
      expect(_live(a).unread(_events(a).single), isTrue);
      _watch(a, first, mute: true);
      expect(_live(a).unread(_events(a).single), isFalse);
      expect(
        () => a.mutate({
          'op': 'watch71',
          'post': first,
          'previous': stamp,
          'enabled': false,
        }),
        throwsA(isA<CommunityError>()),
      );
      _watch(a, first, mute: false);
      expect(_live(a).unread(_events(a).single), isFalse);
      final removed = b.uuid();
      send(removed, 'اتفقنا لو اتأخرت هكلمه بدري.', parent: root, to: first);
      expect(_live(a).unread(_events(a).first), isTrue);
      a.mutate({'op': 'report', 'post': removed, 'reason': 'abuse'});
      expect(_events(a), hasLength(1));
      b.mutate({'op': 'block', 'member': a.viewer, 'enabled': true});
      expect(_events(a), isEmpty);
      expect(a.watch71, isEmpty);
      b.mutate({'op': 'block', 'member': a.viewer, 'enabled': false});
      expect(_events(a), isEmpty);
    },
  );
  test(
    'No stale activity after ancestor deletion and no sibling or forged event accepted',
    () {
      final x = _Scenario();
      _watch(x.w, x.first);
      final id = x.send(
        x.third,
        'اللي شجعني إني حسيت إنه فاهمني.',
        parent: x.root,
        to: x.first,
      );
      x.w.useExample(x.owner);
      final feed = x.w.feed();
      final e = _events(x.w).single;
      final tampered = {
        ...feed,
        'activity': [
          {...e, 'branch': x.again},
          {...e, 'actor': x.owner},
          e,
          e,
        ],
      };
      expect(LiveState.fromJson(tampered).activity, [e]);
      _watch(x.w, id);
      x.w.useExample(x.peer);
      x.w.mutate({'op': 'withdraw', 'post': x.first});
      x.w.useExample(x.owner);
      expect(x.w.watch71, isEmpty);
      expect(_events(x.w), isEmpty);
      expect(() => _watch(x.w, id), throwsA(isA<CommunityError>()));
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
      'Follow one response, jump to a continuation, mute and stop $variant',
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
        SharedPreferences.setMockInitialValues({});

        final x = _Scenario();
        Future<void> mount() async {
          await t.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('review-screen'),
              child: LocalPlayground(temporary: true, world: x.w),
            ),
          );
          await t.pumpAndSettle();
        }

        await mount();
        await _press(t, 'live-open-${x.root}');
        if (key('by-time69').evaluate().isNotEmpty) {
          await _press(t, 'by-time69');
        }
        await _press(t, 'live-menu-${x.first}');
        await _press(t, 'watch71-${x.first}');
        expect(_live(x.w).watch71.keys, [x.first]);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpAndSettle();
        final id = x.send(
          x.third,
          'ده اللي عملته. استنيت لما بقينا لوحدنا وسألته، وسيبت له القرار.',
          parent: x.root,
          to: x.first,
        );
        x.w.useExample(x.owner);
        await mount();
        await _press(t, 'live-tab-2');
        final tile = key('live-event-$id');
        await Scrollable.ensureVisible(t.element(tile), alignment: .35);
        await t.pumpAndSettle();
        expect(key('watch71-anchor-$id'), findsOneWidget);
        await saveReview(t, 'local-watch-alert71-$variant');
        await _press(t, 'live-event-$id');
        expect(key('live-thread-entry-$id'), findsOneWidget);
        await _press(t, 'live-thread-back');
        await _press(t, 'watch71-manage');
        await saveReview(t, 'local-watch71-$variant');
        await _press(t, 'watch71-mute-${x.first}');
        expect(_live(x.w).watch71[x.first]?['muted'], isTrue);
        await _press(t, 'watch71-mute-${x.first}');
        expect(_live(x.w).watch71[x.first]?['muted'], isFalse);
        await _press(t, 'watch71-stop-${x.first}');
        expect(_live(x.w).watch71, isEmpty);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      },
    );
  }
}
