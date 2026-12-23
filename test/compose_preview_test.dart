import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/post_artwork.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/post_intent.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets(
    'Preview keeps the typed post private until explicit publication',
    (t) async {
      final db = await launch(t, 390);
      final before = await db.load();
      await press(t, key('create'));
      await press(t, key('compose-topic'));
      await press(t, key('compose-topic-life'));
      await press(t, key('pick-intent'));
      await press(t, key('intent-listen'));
      const title = 'إيه اللي بيفرق في يومكم؟';
      const text = '$title\nأنا بدأت أتمشى كل يوم قبل ما أنزل للشغل.';
      await t.enterText(key('post-body'), text);
      await t.pumpAndSettle();
      await press(t, key('compose-preview'));
      final preview = key('post-preview');
      expect(preview, findsOneWidget);
      expect(
        find.descendant(of: preview, matching: find.text(title)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: preview,
          matching: find.text('سؤال في الحياة اليومية'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: preview,
          matching: find.text(PostIntent.listen.label),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: preview, matching: find.byType(PostArtwork)),
        findsNothing,
      );
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(t.widget<TextField>(key('post-body')).controller!.text, text);
      await press(t, key('compose-card'));
      await press(t, key('compose-preview'));
      expect(
        find.descendant(of: preview, matching: find.byType(PostArtwork)),
        findsOneWidget,
      );
      expect((await db.load())['posts'], before['posts']);
      expect(db.prefs.containsKey('ghareeb.drafts.v1.me'), isFalse);
      await press(t, key('compose-edit'));
      await press(t, key('save-draft'));
      await press(t, key('create'));
      await press(t, key('compose-preview'));
      expect(
        find.descendant(of: preview, matching: find.byType(PostArtwork)),
        findsOneWidget,
      );
      await press(t, key('publish'));
      final board = Community.fromJson(await db.load());
      final post = board.threads.first;
      expect(post.body, text);
      expect(post.illustrated, isTrue);
      expect(post.topic, 'life');
      expect(post.intent, PostIntent.listen);
      expect(db.prefs.containsKey('ghareeb.drafts.v1.me'), isFalse);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Preview preserves long text at narrow widths and large type', (
    t,
  ) async {
    await launch(t, 320, scale: 2);
    await press(t, key('create'));
    final text =
        'حكايتي\n${List.filled(14, "اتعلمت إن الوقت اللي بقضيه مع أصحابي مهم.").join("\n")}';
    await t.enterText(key('post-body'), text);
    await t.pumpAndSettle();
    await press(t, key('compose-preview'));
    expect(key('post-preview'), findsOneWidget);
    await press(t, key('compose-edit'));
    await press(t, key('compose-card'));
    await press(t, key('compose-preview'));
    expect(key('post-preview'), findsOneWidget);
    await press(t, key('compose-edit'));
    expect(t.widget<TextField>(key('post-body')).controller!.text, text);
    expect(t.takeException(), isNull);
  });

  testWidgets('Replies do not offer post modes or artwork previews', (t) async {
    await launch(t, 390);
    await press(t, key('discussion-link-t0'));
    await press(t, key('reply'));
    expect(key('post-body'), findsOneWidget);
    expect(key('compose-card'), findsNothing);
    expect(key('compose-text'), findsNothing);
    expect(key('compose-preview'), findsNothing);
  });
}
