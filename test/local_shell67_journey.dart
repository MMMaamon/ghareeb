part of 'local_playground_test.dart';

void _shellJourneys67() {
  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final v = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('Social shell, ephemeral note, settings and safety $v', (
      t,
    ) async {
      final w = await _start(t, size: size, scale: scale, dark: dark);
      expect(key('nav-discover67'), findsOneWidget);
      expect(key('nav-publish67'), findsOneWidget);
      await saveReview(t, 'local-home67-$v');
      await _press(t, 'daily67');
      const words = 'فضلت أسمعه من غير ما أقاطعه، وبعدها سألته محتاج مني إيه.';
      await t.enterText(key('daily67-body'), words);
      await t.pumpAndSettle();
      await _press(t, 'daily67-publish');
      expect(find.text(words), findsOneWidget);
      expect(w.posts.values.any((e) => e['body'] == words), isFalse);
      await saveReview(t, 'local-daily67-$v');
      await _press(t, 'daily67-remove');
      expect(find.text(words), findsNothing);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await _press(t, 'live-tab-4');
      if (key('account-safety67').evaluate().isEmpty) {
        await t.scrollUntilVisible(
          key('account-safety67'),
          180,
          scrollable: find
              .descendant(
                of: find.byKey(const PageStorageKey('live-account')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await t.pumpAndSettle();
      }
      await _press(t, 'account-safety67');
      expect(key('safety67-screen'), findsOneWidget);
      await saveReview(t, 'local-safety67-$v');
      await _finish(t);
    });
  }
  testWidgets(
    'Social shell follows only the selected community and opens own portrait',
    (t) async {
      await _start(t);
      await _press(t, 'nav-discover67');
      await _press(t, 'communities94');
      await _press(t, 'discover67-topic-work');
      await _press(t, 'topic-follow67');
      expect(_session(t).daily67['topics'], ['work']);
      await _press(t, 'live-all');
      final work = _session(
        t,
      ).board!.threads.firstWhere((e) => e.topic == 'work');
      await _visible(t, 'live-card-${work.id}');
      await _press(t, 'live-feed-options');
      await _press(t, 'live-select-newest');
      await _press(t, 'nav-portrait67');
      expect(key('person91-posts'), findsOneWidget);
      await _press(t, 'person91-more');
      expect(key('portrait-all'), findsOneWidget);
      await _finish(t);
    },
  );
}
