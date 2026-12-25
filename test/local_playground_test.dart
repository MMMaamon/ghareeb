import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/ground.dart';
import 'package:ghareeb/data/heard.dart';
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/impact/impact.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/client.dart';
import 'package:ghareeb/local/world.dart';
import 'package:ghareeb/privacy/guest_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, nameless91;

part 'local_care_journey.dart';
part 'local_shell67_journey.dart';
part 'local_ground_journey.dart';
part 'local_pick_journey.dart';
part 'local_passage_journey.dart';
part 'local_voice_journey.dart';
part 'local_heard_journey.dart';
part 'local_circle_journey.dart';
part 'local_opinion_journey.dart';

ProviderContainer _scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('live-home')), listen: false);

LiveState _session(WidgetTester t) => _scope(t).read(liveProvider);

Future<LocalWorld> _start(
  WidgetTester t, {
  Size size = const Size(1080, 1180),
  double scale = 1,
  bool dark = false,
}) async {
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
  final world = LocalWorld.seeded();
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('review-screen'),
      child: LocalPlayground(nameless: true, temporary: true, world: world),
    ),
  );
  await t.pumpAndSettle();
  expect(key('live-home'), findsOneWidget);
  expect(key('local-picker'), findsOneWidget);
  expect(_scope(t).read(liveHttpProvider), isA<PlaygroundClient>());
  expect(_session(t).me!.id, world.examples.first);
  expect(_session(t).offline, isFalse);
  return world;
}

Future<void> _visible(
  WidgetTester t,
  String id, {
  double alignment = .5,
}) async {
  final target = key(id);
  if (target.evaluate().isEmpty) {
    final explore = find.byKey(const PageStorageKey('discover67'));
    final scrollables = find.descendant(
      of: explore.evaluate().isEmpty ? find.byType(RefreshIndicator) : explore,
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    await t.scrollUntilVisible(
      target,
      160,
      scrollable: scrollables.first,
      maxScrolls: 20,
    );
    await t.pumpAndSettle();
  }
  expect(target, findsOneWidget, reason: id);
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: alignment);
    await t.pumpAndSettle();
  }
}

Future<void> _press(WidgetTester t, String id) async {
  await _visible(t, id);
  expect(key(id).hitTestable(), findsOneWidget, reason: id);
  await t.tap(key(id));
  await t.pumpAndSettle();
}

/// Nicknames are a labelled switch beside the feed's other choices.
Future<void> _toggleAliases(WidgetTester t) async {
  await _press(t, 'live-feed-options');
  await _press(t, 'live-mask');
  await t.tapAt(const Offset(8, 8));
  await t.pumpAndSettle();
  expect(key('live-mask'), findsNothing);
}

Future<void> _switchTo(WidgetTester t, String person) async {
  final oldScope = _scope(t);
  await _press(t, 'local-picker');
  await _press(t, 'local-person-$person');
  expect(_scope(t), isNot(same(oldScope)));
  expect(_scope(t).read(liveHttpProvider), isA<PlaygroundClient>());
  expect(_session(t).me!.id, person);
  expect(_session(t).offline, isFalse);
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

void main() {
  _shellJourneys67();
  testWidgets(
    'Guest idle expiry starts a new local community with a fresh provider tree',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      SharedPreferences.setMockInitialValues({'private': 'untouched'});
      await t.pumpWidget(
        const GuestSession(
          child: LocalPlayground(nameless: true, temporary: true),
        ),
      );
      await t.pumpAndSettle();
      final previous = _scope(t).read(liveHttpProvider) as PlaygroundClient;
      await _switchTo(t, previous.world.examples[1]);
      await t.pump(GuestSession.idleLimit + const Duration(seconds: 1));
      await t.pumpAndSettle();
      final current = _scope(t).read(liveHttpProvider) as PlaygroundClient;
      expect(current.world, isNot(same(previous.world)));
      expect(current.world.viewer, current.world.examples.first);
      expect(current.world.messages, isEmpty);
      expect((await SharedPreferences.getInstance()).getKeys(), {'private'});
      await _finish(t);
    },
  );
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);
  _careJourney();
  _groundJourney();
  _pickJourney();
  _passageJourney();
  _voiceJourney();
  _heardJourney();
  _circleJourney();
  _opinionJourney();

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('The local timeline and persona switcher at $variant', (
      t,
    ) async {
      final w = await _start(t, size: size, scale: scale, dark: dark);
      final card = 'live-card-${_session(t).board!.threads.first.id}';
      await _visible(t, card, alignment: .08);
      if (size.width < 420) {
        await Scrollable.ensureVisible(t.element(key(card)), alignment: .12);
        await t.pumpAndSettle();
      }
      expect(key('local-picker').hitTestable(), findsOneWidget);
      await saveReview(t, 'local-social-$variant');
      await _press(t, 'local-picker');
      expect(key('local-person-${w.examples[1]}'), findsOneWidget);
      await saveReview(t, 'local-switch-$variant');
      await _press(t, 'local-person-${w.examples[1]}');
      expect(_session(t).me!.id, w.examples[1]);
      expect(_session(t).board!.members, hasLength(4));
      await _finish(t);
    });
  }

  testWidgets(
    'Local reaction and thank-you reach only their two participants',
    (t) async {
      final w = await _start(t);
      final people = w.examples;
      final story = _session(t).board!.threads.first;
      expect(story.authorId, people[1]);
      final initial = w.posts.length;
      await _press(t, 'live-impact-${story.id}');
      await _press(t, 'react-more81-${story.id}');
      await _press(t, 'live-effect-support');
      expect(
        _session(t).board!.myImpacts['post:${story.id}'],
        ImpactKind.support,
      );
      expect(w.posts, hasLength(initial));
      await _switchTo(t, people[1]);
      final incoming = _session(t).activity.first;
      expect(incoming['kind'], 'impact');
      expect(incoming['actor'], people[0]);
      expect(incoming['post'], story.id);
      final id = incoming['id'] as String;
      await _press(t, 'live-tab-2');
      await _press(t, 'live-thank-$id');
      expect(key('live-unthank-$id'), findsOneWidget);
      await _switchTo(t, people[2]);
      expect(_session(t).activity.any((e) => e['id'] == id), isFalse);
      expect(
        _session(t).board!.myImpacts.containsKey('post:${story.id}'),
        isFalse,
      );
      await _switchTo(t, people[0]);
      final thanks = _session(t).activity.first;
      expect(thanks['kind'], 'thanks');
      expect(thanks['actor'], people[1]);
      expect(thanks['post'], story.id);
      expect(thanks['effect'], 'support');
      expect(w.posts, hasLength(initial));
      await _finish(t);
    },
  );

  testWidgets(
    'Publish locally, answer as another persona, open the exact notification',
    (t) async {
      final w = await _start(t);
      const post =
          'النهارده سبت زميلي يختار الوقت اللي يحب يحكي فيه. إزاي أطمن عليه بكرة؟';
      const answer = 'هسأله لو يحب نتمشى سوا وأسيبه يحدد نتكلم في إيه.';
      final count = w.posts.length;
      await _press(t, 'live-create');
      await t.enterText(key('live-body'), post);
      await t.pumpAndSettle();
      await _press(t, 'live-review');
      expect(w.posts, hasLength(count));
      await _press(t, 'live-publish');
      final published = _session(t).board!.threads.first;
      expect(published.body, post);
      expect(published.authorId, w.examples.first);
      await _switchTo(t, w.examples[1]);
      await _press(t, 'live-open-${published.id}');
      await _press(t, 'live-reply-${published.id}');
      await t.enterText(key('live-body'), answer);
      await t.pumpAndSettle();
      await _press(t, 'live-review');
      await _press(t, 'live-publish');
      await _press(t, 'live-thread-back');
      final reply = _session(t).board!.replies[published.id]!.single;
      expect(reply.authorId, w.examples[1]);
      expect(reply.body, answer);
      expect(w.posts, hasLength(count + 2));
      await _switchTo(t, w.examples.first);
      final alert = _session(t).activity.first;
      expect(alert['post'], reply.id);
      await _press(t, 'live-tab-2');
      await _press(t, 'live-event-${alert["id"]}');
      expect(key('live-thread-entry-${reply.id}'), findsOneWidget);
      expect(find.text(answer), findsWidgets);
      await _press(t, 'live-thread-back');
      expect(key('live-event-${alert["id"]}'), findsOneWidget);
      await _finish(t);
    },
  );

  testWidgets('Public effect cards lead back to the exact seeded exchange', (
    t,
  ) async {
    await _start(t);
    final board = _session(t).board!;
    final root = board.threads.first;
    final reply = board.replies[root.id]!.single;
    await _press(t, 'live-feed-options');
    await _press(t, 'live-select-effects');
    expect(key('live-effect-card-${reply.id}'), findsOneWidget);
    for (final (part, target) in [('target', root.id), ('reply', reply.id)]) {
      await _press(t, 'live-effect-$part-${reply.id}');
      expect(key('live-thread-entry-$target'), findsOneWidget);
      await _press(t, 'live-thread-back');
      expect(key('live-effect-card-${reply.id}'), findsOneWidget);
    }
    await _finish(t);
  });

  testWidgets('A reset is explicit and retires the previous set of personas', (
    t,
  ) async {
    final w = await _start(t);
    final oldIds = w.examples.toSet();
    final oldPosts = w.posts.keys.toSet();
    await _press(t, 'local-picker');
    await _press(t, 'local-reset');
    expect(oldIds, w.members.keys.toSet());
    await _press(t, 'local-reset-confirm');
    final next = _session(t).board!;
    expect(next.members, hasLength(4));
    expect(next.members.keys.toSet().intersection(oldIds), isEmpty);
    expect(next.entries.keys.toSet().intersection(oldPosts), isEmpty);
    await _finish(t);
  });
}
