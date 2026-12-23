import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart';
import 'widget_helpers.dart' show key, press;

Future<void> _checkButton(WidgetTester t, String id) async {
  final control = key(id);
  await t.ensureVisible(control);
  await t.pumpAndSettle();
  expect(Directionality.of(t.element(control)), TextDirection.rtl);
  expect(control.hitTestable(), findsOneWidget, reason: id);
  expect(t.getSize(control).shortestSide, greaterThanOrEqualTo(48), reason: id);
  final data = t.getSemantics(control).getSemanticsData();
  expect(data.hasAction(ui.SemanticsAction.tap), isTrue, reason: id);
  expect('${data.label} ${data.tooltip}', matches(RegExp('[ء-ي]')), reason: id);
}

Future<void> _reviewCoffee(WidgetTester t, String variant) async {
  await press(t, key('coffee-open'));
  await saveReview(t, 'coffee-lobby-$variant');
  await press(t, key('coffee-consent'));
  await press(t, key('coffee-join'));
  await saveReview(t, 'coffee-$variant');

  const reply = 'عجبتني فكرة المشي. ساعات الحكاية بتيجي لوحدها في الطريق.';
  await press(t, key('coffee-reply-m3'));
  await t.enterText(key('coffee-text-m3'), reply);
  await t.pumpAndSettle();
  await saveReview(t, 'coffee-reply-$variant');
  await press(t, key('coffee-add-m3'));
  expect(find.text(reply), findsOneWidget);
  await saveReview(t, 'coffee-sent-$variant');

  const draft = 'ممكن أعدّي عليه بقهوة وأسيبه يحكي براحته.';
  await press(t, key('coffee-react-m3'));
  await t.enterText(key('coffee-text-own'), draft);
  FocusManager.instance.primaryFocus?.unfocus();
  await t.pumpAndSettle();
  await press(t, key('coffee-index'));
  expect(key('coffee-index-all'), findsOneWidget);
  await saveReview(t, 'coffee-index-$variant');
  await press(t, key('coffee-index-drafts'));
  expect(key('coffee-index-draft-checkin-own'), findsOneWidget);
  await saveReview(t, 'coffee-index-drafts-$variant');
  await press(t, key('coffee-index-sent'));
  expect(key('coffee-index-sent-checkin-m3'), findsOneWidget);
  await saveReview(t, 'coffee-index-sent-$variant');
  await press(t, key('coffee-index-close'));
  expect(find.text(draft), findsOneWidget);

  await press(t, key('coffee-switch'));
  expect(key('coffee-table-work'), findsWidgets);
  await saveReview(t, 'coffee-switch-$variant');
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
  expect(find.text(reply), findsOneWidget);
  await press(t, key('coffee-leave'));
  await press(t, key('coffee-confirm-leave'));
  expect(find.text(reply), findsNothing);
  expect(find.text(draft), findsNothing);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  for (final (size, scale, dark) in const [
    (Size(320, 640), 1.35, false),
    (Size(390, 844), 1.0, false),
    (Size(390, 844), 1.0, true),
    (Size(1280, 900), 1.0, false),
  ]) {
    final variant = '${size.width.toInt()}-${dark ? "dark" : "light"}';
    testWidgets('Arabic community flow, layout and button labels at $variant', (
      t,
    ) async {
      await mountReview(t, size, scale, dark);
      final theme = Theme.of(t.element(key('enter')));
      expect(theme.brightness, dark ? Brightness.dark : Brightness.light);
      await saveReview(t, 'welcome-$variant');
      if (key('quick-open').evaluate().isNotEmpty) {
        await press(t, key('quick-open'));
        await saveReview(t, 'quick-$variant');
        await press(t, key('quick-card-outing'));
        await press(t, key('quick-option-ask'));
        await t.ensureVisible(find.text(scenarios.first.question).first);
        await t.pumpAndSettle();
        await saveReview(t, 'choice-$variant');
        await press(t, key('quick-exit'));
      }
      if (key('relay-open').evaluate().isNotEmpty) {
        await press(t, key('relay-open'));
        await t.enterText(key('relay-input'), '١٠٠ ٢٣٤ ٥٦٣');
        await press(t, key('relay-consent'));
        await press(t, key('relay-submit'));
        await press(t, key('relay-option-change'));
        await saveReview(t, 'guess-$variant');
        await press(t, key('relay-submit'));
        await t.enterText(key('relay-input'), '104 234 569');
        await press(t, key('relay-submit'));
        expect(find.text('نكمّل كلام؟'), findsOneWidget);
        await t.ensureVisible(key('after-round-toggle'));
        await t.pumpAndSettle();
        await saveReview(t, 'conversation-$variant');
        await press(t, key('relay-exit'));
      }
      await _checkButton(t, 'face-2');
      await press(t, key('face-2'));
      await t.enterText(key('birth'), '٠٥٠٤١٩٩٦');
      await _checkButton(t, 'enter');
      await press(t, key('enter'));
      await saveReview(t, 'home-$variant');
      final toggle = key('replies-toggle-t0');
      if (toggle.hitTestable().evaluate().isEmpty) {
        await Scrollable.ensureVisible(t.element(toggle), alignment: .55);
        await t.pumpAndSettle();
      }
      await t.tap(toggle);
      await t.pumpAndSettle();
      expect(key('inline-replies-t0'), findsOneWidget);
      await saveReview(t, 'inline-$variant');
      await press(t, key('bookmark-t0'));
      await t.ensureVisible(key('inline-unread-t0'));
      await t.pumpAndSettle();
      await saveReview(t, 'unread-preview-$variant');
      await press(t, key('inline-unread-t0'));
      await saveReview(t, 'thread-unread-$variant');
      await press(t, find.byType(BackButton));
      await press(t, key('bookmark-t0'));
      await press(t, toggle);
      await press(t, find.text('الرئيسية'));
      await press(t, key('explore-open'));
      await saveReview(t, 'explore-$variant');
      await press(t, key('explore-tab-questions'));
      await saveReview(t, 'questions-$variant');
      await press(t, key('explore-tab-all'));
      await press(t, key('explore-topic-mind'));
      await saveReview(t, 'community-$variant');
      await press(t, find.text('الرئيسية'));
      if (size.width < 880) {
        await press(t, find.byTooltip('بحث'));
      } else {
        await press(t, key('search'));
      }
      await saveReview(t, 'finder-$variant');
      await t.enterText(key('search'), 'ورق');
      await t.pumpAndSettle();
      expect(key('find-author-m1'), findsOneWidget);
      await saveReview(t, 'search-author-$variant');
      await press(t, find.byTooltip('إغلاق البحث'));
      await _checkButton(t, 'quick-reply-t0');
      await press(t, key('quick-reply-t0'));
      await t.enterText(
        key('post-body'),
        'كنت مكانك، وفرق معايا إني أقول محتاج وقت أفكّر.',
      );
      await t.pumpAndSettle();
      await saveReview(t, 'reply-$variant');
      await press(t, find.byTooltip('إغلاق'));
      await press(t, find.text('تجاهل التعديلات'));
      await press(t, find.text('الرئيسية'));
      await press(t, find.byTooltip('مظهر التطبيق'));
      await press(t, key('palette-open'));
      await saveReview(t, 'palette-$variant');
      await press(t, key('palette-violet'));
      if (key('coffee-open').evaluate().isNotEmpty) {
        await _reviewCoffee(t, variant);
      }
      await _checkButton(t, 'highlight-m1');
      await press(t, key('highlight-m1'));
      expect(key('highlights-viewer'), findsOneWidget);
      await saveReview(t, 'highlight-$variant');
      await _checkButton(t, 'highlight-reply');
      await press(t, key('highlight-reply'));
      const advice = 'جرّب تصميم واحد لمحل قريب منك. رأي أول عميل هيفرق معاك.';
      await t.enterText(key('post-body'), advice);
      await t.pumpAndSettle();
      await saveReview(t, 'highlight-compose-$variant');
      await press(t, key('save-draft'));
      await saveReview(t, 'highlight-draft-$variant');
      await press(t, key('highlight-reply'));
      expect(t.widget<TextField>(key('post-body')).controller!.text, advice);
      await press(t, key('publish'));
      expect(key('highlight-sent'), findsOneWidget);
      await saveReview(t, 'highlight-sent-$variant');
      await press(t, key('highlight-next'));
      await press(t, key('highlight-close'));
      await saveReview(t, 'highlight-seen-$variant');
      await press(t, key('highlight-m1'));
      await press(t, key('highlight-thread'));
      expect(key('reply'), findsOneWidget);
      await saveReview(t, 'thread-$variant');
      await press(t, key('thread-latest'));
      await saveReview(t, 'thread-resume-$variant');
      await press(t, key('thread-resume'));
      await press(t, key('thread-people'));
      expect(key('thread-people-sheet'), findsOneWidget);
      await saveReview(t, 'participants-$variant');
      await press(t, find.byTooltip('إغلاق'));
      await press(t, key('author-name-t0'));
      await saveReview(t, 'author-$variant');
      await press(t, key('author-topic-work'));
      await press(t, key('author-posts'));
      await saveReview(t, 'author-topic-$variant');
      await press(t, key('author-close'));
      await press(t, key('impact-post:t0'));
      await press(t, key('impact-choice-understood'));
      await press(t, key('bookmark-t0'));
      // At large text sizes a later reply may not yet be built.
      await t.scrollUntilVisible(
        key('impact-reply:t0-r1'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await press(t, key('impact-reply:t0-r1'));
      await press(t, key('impact-choice-perspective'));
      await press(t, find.byType(BackButton));
      expect(key('highlights-viewer'), findsNothing);

      await _checkButton(t, 'create');
      // Selecting Home also restores the start of a scrolled story strip.
      await press(t, find.text('الرئيسية'));
      await _checkButton(t, 'scenario-open');
      await press(t, key('scenario-open'));
      expect(key('scenario-option-other'), findsOneWidget);
      await saveReview(t, 'scenario-$variant');
      final scope = ProviderScope.containerOf(
        t.element(key('scenario-note')),
        listen: false,
      );
      final day = scope.read(communityProvider).value!.scenario!;
      final today = DateTime.parse(day.dayId);
      final prefs = await SharedPreferences.getInstance();
      // Fictional past days in test-only memory. Always use the normal
      // mutation path so a screenshot also checks the persisted read model.
      for (final offset in [7, 3, 1]) {
        final date = DateTime(today.year, today.month, today.day - offset, 12);
        final id = dayIdFor(date);
        await DemoRepository(
          prefs,
          clock: () => date,
        ).mutate('gh_answer_scenario', {
          'p_day': id,
          'p_option': scenarioForDay(id).options.keys.elementAt(1),
          'p_note': '',
        });
      }
      await press(t, key('scenario-option-${day.scenario.options.keys.first}'));
      await press(t, key('scenario-preview'));
      await press(t, key('scenario-confirm'));
      expect(key('scenario-journal').hitTestable(), findsOneWidget);
      await saveReview(t, 'results-$variant');
      await press(t, key('challenge-${day.dayId}'));
      await saveReview(t, 'challenge-$variant');
      if (key('live-info').evaluate().isNotEmpty) {
        await press(t, key('live-info'));
        await saveReview(t, 'live-$variant');
        await press(t, key('live-help-done'));
      }
      if (key('relay-host').evaluate().isNotEmpty) {
        await press(t, key('relay-host'));
        expect(key('relay-code'), findsOneWidget);
        await saveReview(t, 'invite-$variant');
        await press(t, key('relay-exit'));
      }
      await press(t, find.text('إلغاء'));
      await t.pumpAndSettle();

      await press(t, key('create'));
      expect(key('post-body'), findsOneWidget);
      await press(t, key('compose-topic'));
      await press(t, key('compose-topic-life'));
      await t.enterText(
        key('post-body'),
        'إيه العادة اللي فرقت معاكم؟\nبدأت أتمشّى قبل الشغل من غير سماعات. نص ساعة كل يوم خلّتني أركّز أكتر وأرجع للرسم تاني.',
      );
      await t.pumpAndSettle();
      await press(t, key('compose-card'));
      await saveReview(t, 'compose-$variant');
      await press(t, key('compose-preview'));
      expect(key('post-preview'), findsOneWidget);
      await saveReview(t, 'preview-$variant');
      await press(t, key('compose-edit'));
      await press(t, key('publish'));
      expect(key('post-body'), findsNothing);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      await press(t, find.text('النشاط').first);
      await saveReview(t, 'activity-$variant');
      await press(t, key('activity-unread'));
      await saveReview(t, 'activity-unread-$variant');
      await press(t, key('activity-all'));
      await press(t, find.byType(BackButton));
      // Local fixture only. Route every selection through the regular store.
      for (final id in ['t1', 't2', 't3', 't4', 't5']) {
        await scope.read(savedProvider.notifier).toggle(id);
      }
      await t.pumpAndSettle();
      await press(t, find.text('المحفوظات'));
      await saveReview(t, 'saved-$variant');
      await press(t, key('saved-grid'));
      await saveReview(t, 'collections-$variant');
      await press(t, key('saved-unread'));
      await saveReview(t, 'saved-new-$variant');
      await press(t, key('saved-unread'));
      await press(t, key('grid-bookmark-t0'));
      expect(key('bookmark-undo'), findsOneWidget);
      await saveReview(t, 'saved-undo-$variant');
      await press(t, key('bookmark-undo'));
      expect(key('saved-tile-t0'), findsOneWidget);
      await scope
          .read(communityProvider.notifier)
          .publish(
            'work',
            'reply',
            'أنا كمان جرّبت أبدأ بخطوة صغيرة. خصّصت نص ساعة كل يوم للتعلّم.',
            parent: 't0',
          );
      await t.pumpAndSettle();
      await press(t, find.text('شخصيتي'));
      expect(key('profile-list'), findsOneWidget);
      await saveReview(t, 'profile-$variant');
      await press(t, key('profile-history'));
      await saveReview(t, 'my-history-$variant');
      await press(t, key('profile-history-back'));
      await press(t, key('impact-history-open'));
      await saveReview(t, 'appreciated-$variant');
      await press(t, key('impact-history-back'));
      if (key('pair-open').evaluate().isNotEmpty) {
        await press(t, key('pair-open'));
        await press(t, key('pair-consent'));
        await press(t, key('pair-start'));
        await saveReview(t, 'pair-$variant');
        await press(t, key('pair-end'));
        await press(t, key('pair-return'));
      }
      await press(t, key('field-open'));
      await saveReview(t, 'field-$variant');
      await press(t, find.byType(BackButton));
      await press(t, key('profile-look'));
      await saveReview(t, 'cover-$variant');
      await press(t, find.byTooltip('إغلاق'));
      await press(t, key('profile-notes'));
      await press(t, find.text('افتح دفتري'));
      await t.enterText(
        key('note-body'),
        'قبل ما أقترح حلّ، أسأل لو صاحب الحكاية محتاج حد يسمعه.',
      );
      await press(t, find.text('حفظ الملاحظة'));
      await saveReview(t, 'notebook-$variant');
      await press(t, find.byType(BackButton));
      await t.pumpAndSettle();
      await _checkButton(t, 'journal-open');
      await press(t, key('journal-open'));
      expect(key('journal-list'), findsOneWidget);
      await press(t, key('journal-day-${day.dayId}'));
      await saveReview(t, 'journal-$variant');
      await press(t, key('journal-close'));
      await press(t, find.text('الرئيسية'));
      await press(t, find.text('الرئيسية'));
      await _readingScenes(t, scope, variant);
      expect(t.takeException(), isNull);
    });

    testWidgets('Respond to an individual comment from the feed at $variant', (
      t,
    ) async {
      await mountReview(t, size, scale, dark);
      await press(t, key('face-2'));
      await t.enterText(key('birth'), '٠٥٠٤١٩٩٦');
      await press(t, key('enter'));
      await press(t, key('replies-toggle-t0'));
      await press(t, key('inline-respond-t0-r1'));
      await t.enterText(
        key('post-body'),
        'عجبتني فكرة العرض. هجرّبها على مثال من عندي وآخد رأي حد من الفريق.',
      );
      await t.pumpAndSettle();
      await saveReview(t, 'inline-compose-$variant');
      await press(t, key('publish'));
      expect(find.byType(ThreadPage), findsNothing);
      final scope = ProviderScope.containerOf(
        t.element(key('inline-replies-t0')),
        listen: false,
      );
      final sent = scope
          .read(communityProvider)
          .requireValue
          .replies['t0']!
          .last;
      final quote = key('inline-source-${sent.id}');
      expect(quote.hitTestable(), findsOneWidget);
      await saveReview(t, 'inline-sent-$variant');
      await press(t, quote);
      expect(
        t.widget<ThreadPage>(find.byType(ThreadPage)).focusReplyId,
        't0-r1',
      );
      await saveReview(t, 'inline-origin-$variant');
      await press(t, find.byType(BackButton));
      await press(t, key('inline-older-t0'));
      expect(key('inline-reply-t0-r0').hitTestable(), findsOneWidget);
      await saveReview(t, 'inline-older-$variant');
      expect(t.takeException(), isNull);
    });

    testWidgets('Find and step through discussion replies at $variant', (
      t,
    ) async {
      await mountReview(t, size, scale, dark);
      await press(t, key('face-2'));
      await t.enterText(key('birth'), '٠٥٠٤١٩٩٦');
      await press(t, key('enter'));
      await press(t, key('discussion-link-t0'));
      final thread = find.byType(ThreadPage);
      final page = t.state(thread);
      final selected = find.byWidgetPredicate(
        (w) => w is EntryCard && w.highlighted,
      );

      await press(t, key('thread-search'));
      expect(key('thread-search-sheet'), findsOneWidget);
      await saveReview(t, 'thread-find-$variant');
      await t.enterText(key('thread-search-query'), 'تصميم');
      await t.pumpAndSettle();
      expect(key('thread-hit-t0-r0'), findsOneWidget);
      expect(key('thread-hit-t0-r1'), findsOneWidget);
      expect(key('thread-hit-t0-r2'), findsNothing);
      await saveReview(t, 'thread-matches-$variant');

      await press(t, key('thread-hit-t0-r0'));
      expect(key('thread-search-sheet'), findsNothing);
      expect(t.widget<EntryCard>(selected).post.id, 't0-r0');
      expect(key('thread-search-next').hitTestable(), findsOneWidget);
      await saveReview(t, 'thread-selected-$variant');
      await press(t, key('thread-search-next'));
      expect(t.widget<EntryCard>(selected).post.id, 't0-r1');
      await saveReview(t, 'thread-next-$variant');
      await press(t, key('thread-resume'));
      expect(t.state(thread), same(page));
      expect(selected, findsNothing);
      expect(key('thread-resume'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}

/// Add the same fictional replies at every width so that the wide display
/// also has enough to scroll. Navigate and leave via the real routes.
Future<void> _readingScenes(
  WidgetTester t,
  ProviderContainer scope,
  String variant,
) async {
  for (final (id, reply) in [
    (
      't2',
      'لما بقفل إشعارات الشغل بفتكر إن اليوم لسه فيه وقت ليا. بقيت أخرج أتمشّى شوية مع أخويا ونسيب التليفونات في البيت.',
    ),
    (
      't1',
      'بحب أتفق على ميعاد تاني وإحنا لسه بنتكلم. كده صاحبي يعرف إني حابب أقابله حتى لو مش قادر أخرج النهارده.',
    ),
    (
      't0',
      'أكتر حاجة ساعدتني كانت إني أجرّب مشروع صغير في المجال الجديد. التجربة وضّحت لي حاجات كتير ماكنتش شايفها في الكورسات.',
    ),
  ]) {
    final post = scope.read(communityProvider).requireValue.entries[id]!;
    await scope
        .read(communityProvider.notifier)
        .publish(post.topic, 'reply', reply, parent: id);
    if (id != 't0') {
      await scope
          .read(communityProvider.notifier)
          .publish(
            post.topic,
            'reply',
            id == 't1'
                ? 'اختيار يوم مناسب لينا إحنا الاتنين ساعدني أتكلم بصراحة.'
                : 'أنا كمان جربت أفصل الإشعارات في الإجازة. فرقت كتير.',
            parent: id,
          );
    }
    await t.pumpAndSettle();
    unawaited(ThreadPage.openEntry(t.element(key('create')), post));
    await t.pumpAndSettle();
    await press(t, key('thread-latest'));
    await press(t, find.byType(BackButton));
    expect(scope.read(readingTrailProvider), contains(id));
  }
  await press(t, find.text('الرئيسية'));
  await t.ensureVisible(key('reading-open'));
  await t.pumpAndSettle();
  await saveReview(t, 'reading-home-$variant');
  await press(t, key('reading-open'));
  await saveReview(t, 'reading-sheet-$variant');
  await press(t, key('reading-resume-t0'));
  expect(key('thread-continue'), findsNothing);
  await press(t, find.byType(BackButton));
  await press(t, key('reading-close'));
  final scroll = t
      .widget<ListView>(find.byKey(const PageStorageKey('reading')))
      .controller!;
  scroll.jumpTo(scroll.position.viewportDimension * 1.55);
  await t.pumpAndSettle();
  await saveReview(t, 'feed-jump-$variant');
  await press(t, key('feed-to-top'));
  expect(key('reading-open').hitTestable(), findsOneWidget);
  await saveReview(t, 'feed-back-$variant');
  await press(t, key('feed-go-back'));
}
