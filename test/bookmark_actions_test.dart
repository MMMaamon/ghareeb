import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';

import 'widget_helpers.dart';

void main() {
  setUpAll(loadFonts);

  Future<ProviderContainer> open(WidgetTester t, {double scale = 1}) async {
    await launch(t, 320, scale: scale);
    final tab = find.text('المحفوظات').first;
    final scope = ProviderScope.containerOf(t.element(tab), listen: false);
    await scope.read(savedProvider.notifier).setSaved('t0', true);
    await t.pumpAndSettle();
    await press(t, tab);
    return scope;
  }

  testWidgets('Intent writes serialize, ignore replies and preserve order', (
    t,
  ) async {
    final scope = await open(t);
    final saved = scope.read(savedProvider.notifier);
    await Future.wait([
      saved.setSaved('t1', true),
      saved.setSaved('t0', true),
      saved.setSaved('t0-r2', true),
      saved.setSaved('missing', true),
      saved.setSaved('t1', true),
    ]);
    expect(scope.read(savedProvider).toList(), ['t0', 't1']);
    await Future.wait([
      saved.setSaved('t1', false),
      saved.setSaved('t1', false),
      saved.toggle('t2'),
      saved.toggle('t2'),
    ]);
    await t.pumpAndSettle();
    expect(scope.read(savedProvider), {'t0'});
    expect(() => scope.read(savedProvider).add('x'), throwsUnsupportedError);
  });

  testWidgets(
    'Undo survives removal of the last saved card at double text size',
    (t) async {
      final scope = await open(t, scale: 2);
      await press(t, key('bookmark-t0'));
      expect(key('bookmark-t0'), findsNothing);
      expect(scope.read(savedProvider), isEmpty);
      await press(t, key('bookmark-undo'));
      expect(scope.read(savedProvider), {'t0'});
      expect(key('bookmark-t0'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Undo cannot bring back a blocked discussion', (t) async {
    final scope = await open(t);
    await press(t, key('bookmark-t0'));
    final undo = t.widget<SnackBarAction>(key('bookmark-undo')).onPressed;
    final author = scope
        .read(communityProvider)
        .requireValue
        .entries['t0']!
        .authorId;
    await scope.read(communityProvider.notifier).block(author, true);
    await t.pumpAndSettle();
    undo();
    await t.pumpAndSettle();
    expect(scope.read(savedProvider), isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('An expired undo cannot write into a fresh saved session', (
    t,
  ) async {
    final scope = await open(t);
    await press(t, key('bookmark-t0'));
    final undo = t.widget<SnackBarAction>(key('bookmark-undo')).onPressed;
    scope.invalidate(savedProvider);
    await t.pumpAndSettle();
    undo();
    await t.pumpAndSettle();
    expect(scope.read(savedProvider), isEmpty);
    expect(t.takeException(), isNull);
  });
}
