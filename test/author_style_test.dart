import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ghareeb/community/post_artwork.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  for (final width in [320.0, 1280.0]) {
    testWidgets('Author topics apply to posts and replies at $width', (
      t,
    ) async {
      await launch(t, width, scale: width == 320 ? 2 : 1);
      await press(t, key('author-name-t0'));
      final portrait = t.getRect(key('author-portrait'));
      final cover = t.getRect(key('author-cover'));
      expect(portrait.top, lessThan(cover.bottom));
      expect(portrait.bottom, greaterThan(cover.bottom));
      if (width > 1000) {
        expect(t.getRect(key('author-all')).right, lessThan(cover.left));
      }
      expect(key('author-entry-t3-r0'), findsOneWidget);
      expect(key('author-topic-life'), findsNothing);
      await press(t, key('author-topic-work'));
      expect(key('author-entry-t3-r0'), findsNothing);
      expect(key('author-entry-t0-r2'), findsOneWidget);
      expect(key('author-entry-t0'), findsOneWidget);
      expect(find.byType(PostArtwork), findsOneWidget);
      await press(t, key('author-replies'));
      expect(key('author-entry-t0-r2'), findsOneWidget);
      expect(key('author-entry-t3-r0'), findsNothing);
      expect(find.byType(PostArtwork), findsNothing);
      await press(t, key('author-topics-all'));
      expect(key('author-entry-t3-r0'), findsOneWidget);
      expect(key('author-entry-t0'), findsNothing);
      await press(t, key('author-topic-money'));
      await press(t, key('author-posts'));
      expect(find.text('مفيش منشورات متاحة دلوقتي.'), findsOneWidget);
      await press(t, key('author-topics-all'));
      expect(key('author-entry-t0'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    'Hidden parent removes the selected topic and author block revokes the cover',
    (t) async {
      await launch(t, 390);
      await press(t, key('author-name-t0'));
      final scope = ProviderScope.containerOf(
        t.element(key('author-page')),
        listen: false,
      );
      final controller = scope.read(communityProvider.notifier);
      await press(t, key('author-topic-money'));
      expect(key('author-entry-t3-r0'), findsOneWidget);
      expect(key('author-entry-t0'), findsNothing);
      await controller.block('m5', true);
      await t.pumpAndSettle();
      expect(key('author-topic-money'), findsNothing);
      expect(key('author-topics-all'), findsNothing);
      expect(key('author-entry-t3-r0'), findsNothing);
      expect(key('author-entry-t0'), findsOneWidget);
      await controller.block('m1', true);
      await t.pumpAndSettle();
      expect(key('author-unavailable'), findsOneWidget);
      expect(key('author-cover'), findsNothing);
      expect(key('author-portrait'), findsNothing);
      expect(find.byType(PostArtwork), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
