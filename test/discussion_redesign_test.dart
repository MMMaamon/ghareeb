import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/post_intent.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('Reading comes before the author and both signature taps agree', (
    t,
  ) async {
    await launch(t, 1280);
    final art = key('post-art-t0');
    final signature = key('author-name-t0');
    await t.ensureVisible(art);
    await t.pumpAndSettle();
    expect(t.getBottomLeft(art).dy, lessThan(t.getTopLeft(signature).dy));
    for (final control in [signature, key('post-author-t0')]) {
      await press(t, control);
      expect(key('author-page'), findsOneWidget);
      expect(key('highlights-viewer'), findsNothing);
      expect(
        t.getTopLeft(key('author-entry-t3-r0')).dy,
        lessThan(t.getTopLeft(key('author-entry-t0')).dy),
      );
      await press(t, key('author-close'));
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('An empty reply explains what to write and returns focus', (
    t,
  ) async {
    await launch(t, 390);
    await press(t, key('quick-reply-t0'));
    await press(t, key('publish'));
    final body = t.widget<TextField>(key('post-body'));
    expect(body.focusNode!.hasFocus, isTrue);
    expect(find.text('اكتب ردّك الأول.'), findsOneWidget);
    await t.enterText(key('post-body'), 'خطوة صغيرة');
    await t.pumpAndSettle();
    expect(find.text('اكتب ردّك الأول.'), findsNothing);
    expect(t.takeException(), isNull);
  });

  if (postIntentsEnabled) {
    testWidgets('Choose the desired response before writing', (t) async {
      await launch(t, 320, scale: 1.35);
      await press(t, key('create'));
      final menu = key('pick-intent');
      expect(
        t.getBottomLeft(menu).dy,
        lessThan(t.getTopLeft(key('post-body')).dy),
      );
      await press(t, menu);
      await press(t, key('intent-listen'));
      expect(find.text('ممكن تسمعني؟'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('Inline appreciation stays with the selected response', (
    t,
  ) async {
    await launch(t, 390);
    await press(t, key('replies-toggle-t0'));
    final control = key('impact-reply:t0-r1');
    await press(t, control);
    await press(t, key('impact-choice-perspective'));
    expect(
      find.descendant(of: control, matching: find.text('غيّرت تفكيري')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: key('impact-post:t0'),
        matching: find.text('غيّرت تفكيري'),
      ),
      findsNothing,
    );
    expect(t.takeException(), isNull);
  });
}
