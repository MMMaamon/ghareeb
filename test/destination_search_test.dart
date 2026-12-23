import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/navigation.dart';
import 'package:ghareeb/community/search.dart';
import 'package:ghareeb/community/search_destinations.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/models.dart';
import 'widget_helpers.dart';

ProviderContainer _scope(WidgetTester t) =>
    ProviderScope.containerOf(t.element(key('create')), listen: false);

Future<void> _start(WidgetTester t, double width) async {
  if (width < 880) {
    await press(t, find.byTooltip('بحث'));
  } else {
    await press(t, key('search'));
  }
  expect(key('find-topic-work'), findsOneWidget);
}

void main() {
  setUpAll(loadFonts);

  for (final width in [320.0, 390.0, 1280.0]) {
    testWidgets('A topic returns to the same Arabic search at $width', (
      t,
    ) async {
      await launch(t, width, scale: width == 320 ? 2 : 1);
      final scope = _scope(t);
      await _start(t, width);
      await t.enterText(key('search'), 'شُـغْل');
      await t.pumpAndSettle();
      expect(key('find-topic-relations'), findsNothing);
      expect(
        t.getSize(key('find-topic-work')).shortestSide,
        greaterThanOrEqualTo(48),
      );
      await press(t, key('find-topic-work'));
      expect(key('community-name-work'), findsOneWidget);
      await press(t, find.text('المحفوظات'));
      await press(t, key('shell-back'));
      expect(key('community-name-work'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(t.widget<TextField>(key('search')).controller!.text, 'شُـغْل');
      expect(key('find-topic-work'), findsOneWidget);
      expect(scope.read(navigationProvider).atRoot, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(key('find-topic-work'), findsNothing);
      expect(key('highlight-m1'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    'Author links use published names, disappear on a block and restore search',
    (t) async {
      await launch(t, 1280);
      final scope = _scope(t);
      await _start(t, 1280);
      await t.enterText(key('search'), 'وَرَقـ');
      await t.pumpAndSettle();
      await press(t, key('find-author-m1'));
      expect(find.text('مشاركات وردود'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(t.widget<TextField>(key('search')).controller!.text, 'وَرَقـ');
      await scope.read(communityProvider.notifier).block('m1', true);
      await t.pumpAndSettle();
      expect(key('find-author-m1'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('A scoped search never exposes unrelated navigation results', (
    t,
  ) async {
    await launch(t, 390);
    await _start(t, 390);
    await press(t, key('find-topic-work'));
    await press(t, find.byTooltip('بحث'));
    await t.enterText(key('search'), 'العلاقات');
    await t.pumpAndSettle();
    expect(key('find-topic-relations'), findsNothing);
    await press(t, find.byTooltip('إغلاق البحث'));
    await press(t, key('shell-back'));
    expect(find.byType(SearchLanding), findsOneWidget);
    await press(t, find.text('المحفوظات'));
    await press(t, find.byTooltip('بحث'));
    await t.enterText(key('search'), 'ورق');
    await t.pumpAndSettle();
    expect(key('find-author-m1'), findsNothing);
    expect(find.byType(SearchLanding), findsNothing);
  });

  testWidgets(
    'Changing width keeps matches, explicit home reset drops the parked query',
    (t) async {
      await launch(t, 390);
      await _start(t, 390);
      await t.enterText(key('search'), 'صحه نفسيه');
      await t.pumpAndSettle();
      t.view.physicalSize = const Size(1280, 830);
      await t.pumpAndSettle();
      await press(t, key('find-topic-mind'));
      await press(t, find.text('الرئيسية'));
      expect(t.widget<TextField>(key('search')).controller!.text, isEmpty);
      expect(find.byType(SearchShortcuts), findsNothing);
      await press(t, find.text('الشغل'));
      await press(t, key('shell-back'));
      expect(t.widget<TextField>(key('search')).controller!.text, isEmpty);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'No people lookup outside demo or for hidden or empty contributions',
    (t) async {
      final db = await launch(t, 390);
      final data = await db.load();
      final board = Community.fromJson(data);
      final demo = searchDestinations(board, '', true);
      expect(demo.authors.map((m) => m.id), isNot(contains(board.me!.id)));
      expect(demo.authors.map((m) => m.id).toSet().length, demo.authors.length);
      expect(searchDestinations(board, 'ورق', false).authors, isEmpty);
      expect(searchDestinations(board, '؟؟؟', true).isEmpty, isTrue);
      final empty = Community.fromJson({...data, 'posts': <Object>[]});
      expect(
        findDestinations(empty, '', labels: const {}, demo: true).authors,
        isEmpty,
      );
    },
  );
}
