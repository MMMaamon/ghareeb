import 'widget_helpers.dart' show loadFonts;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/drafts.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _showThread(
  WidgetTester tester, {
  String? focus,
  bool deep = false,
  bool fromProfile = false,
  double width = 390,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 820);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  var now = DateTime.utc(2026, 1, 1);
  final db = DemoRepository(prefs, clock: () => now);
  await db.mutate('gh_join', {
    'p_birth': '1995-04-15',
    'p_avatar': 2,
    'p_alias': aliases[2],
  });
  if (deep) {
    now = now.add(const Duration(days: 8));
    for (var i = 0; i < 17; i++) {
      now = now.add(const Duration(minutes: 1));
      await db.mutate('gh_publish', {
        'p_kind': 'reply',
        'p_body': i.isEven
            ? 'نصيحتي رقم $i'
            : 'جزء من تجربة شخصية طويلة. ' * 18,
        'p_parent': 't0',
      });
    }
  }
  final board = Community.fromJson(await db.load());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(db),
        localStoreProvider.overrideWithValue(prefs),
      ],
      child: MaterialApp(
        theme: ghareebTheme(false),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: fromProfile
            ? Scaffold(body: EntryCard(board.replies['t0']!.last))
            : ThreadPage('t0', focusReplyId: focus),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target.first);
  await tester.pumpAndSettle();
  await tester.tap(target.first);
  await tester.pumpAndSettle();
}

Finder get _focus =>
    find.byWidgetPredicate((w) => w is EntryCard && w.highlighted);

void main() {
  setUpAll(loadFonts);

  testWidgets(
    'Directed response preserves draft, jumps and loses blocked source',
    (t) async {
      final scope = await _showThread(
        t,
        focus: 't0-r0',
        width: 320,
        scale: 1.35,
      );
      const existing = (body: 'ده رد للنقاش كله', topic: 'work', kind: 'reply');
      await scope.read(draftsProvider.notifier).save('t0', existing);
      await t.pumpAndSettle();
      await _tap(t, find.byKey(const ValueKey('reply-to-t0-r0')));
      expect(find.text('ردّ على تعليق'), findsOneWidget);
      expect(find.byKey(const ValueKey('save-draft')), findsNothing);
      expect(find.text(existing.body), findsNothing);
      const body = 'هجرب طريقتك في البداية، شكرًا.';
      await t.enterText(find.byKey(const ValueKey('post-body')), body);
      await _tap(t, find.byTooltip('إغلاق'));
      await _tap(t, find.text('كمّل الكتابة'));
      expect(find.text(body), findsOneWidget);
      await _tap(t, find.byKey(const ValueKey('publish')));
      final mine = t.widget<EntryCard>(_focus).post;
      expect(mine.body, body);
      expect(mine.replyTo, 't0-r0');
      expect(scope.read(draftsProvider)['t0'], existing);
      final ref = find.byKey(ValueKey('source-${mine.id}'));
      await _tap(t, ref);
      expect(t.widget<EntryCard>(_focus).post.id, 't0-r0');
      await scope.read(communityProvider.notifier).block('m0', true);
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text(body),
        230,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(ref, findsNothing);
      expect(find.textContaining('أنا بدأت بتصميم منيو'), findsNothing);
      expect(find.text(body), findsOneWidget);
      expect(scope.read(draftsProvider)['t0'], existing);
    },
  );

  testWidgets('Stale directed composer drops quote and prevents sending', (
    t,
  ) async {
    final scope = await _showThread(t, focus: 't0-r0');
    await _tap(t, find.byKey(const ValueKey('reply-to-t0-r0')));
    await t.enterText(find.byKey(const ValueKey('post-body')), 'موجود للتجربة');
    await scope.read(communityProvider.notifier).block('m0', true);
    await t.pumpAndSettle();
    expect(find.textContaining('أنا بدأت بتصميم منيو'), findsNothing);
    expect(find.text('المشاركة لم تعد متاحة.'), findsOneWidget);
    expect(
      t.widget<FilledButton>(find.byKey(const ValueKey('publish'))).onPressed,
      isNull,
    );
  });

  testWidgets('A profile reply opens at its exact, deeply nested position', (
    t,
  ) async {
    await _showThread(
      t,
      fromProfile: true,
      deep: true,
      width: 320,
      scale: 1.35,
    );
    await _tap(t, find.text('النقاش'));
    expect(t.widget<EntryCard>(_focus).post.body, 'نصيحتي رقم 16');
    expect(find.text('نصيحتي رقم 16').hitTestable(), findsOneWidget);
    await _tap(t, find.byTooltip('أول النقاش'));
    expect(
      find.textContaining('إزاي أغيّر مجالي').hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('Direct focus reaches a middle reply and labels the host', (
    t,
  ) async {
    final container = await _showThread(
      t,
      deep: true,
      focus: 't0-r2',
      width: 320,
      scale: 1.35,
    );
    expect(t.widget<EntryCard>(_focus).post.id, 't0-r2');
    expect(find.text('صاحب النقاش').hitTestable(), findsOneWidget);
    await container.read(communityProvider.notifier).block('m1', true);
    await t.pumpAndSettle();
    expect(find.text('المشاركة لم تعد متاحة.'), findsOneWidget);
    expect(find.byType(EntryCard), findsNothing);
    expect(find.byKey(const ValueKey('reply')), findsNothing);
  });

  testWidgets('Block drops the selected reply while keeping visible siblings', (
    t,
  ) async {
    final container = await _showThread(t, focus: 't0-r0');
    expect(_focus, findsOneWidget);
    await container.read(communityProvider.notifier).block('m0', true);
    await t.pumpAndSettle();
    expect(_focus, findsNothing);
    expect(find.textContaining('أنا بدأت بتصميم منيو'), findsNothing);
    expect(find.text('الردود (2)'), findsOneWidget);
  });

  testWidgets(
    'Reply sort is local and ignores a match from a different thread',
    (t) async {
      final container = await _showThread(t, focus: 't1-r0', width: 1080);
      expect(_focus, findsNothing);
      final before = container
          .read(communityProvider)
          .requireValue
          .replies['t0']!;
      await _tap(t, find.byTooltip('ترتيب الردود'));
      await _tap(t, find.text('الأحدث'));
      await _tap(t, find.byTooltip('أول النقاش'));
      await t.ensureVisible(find.byTooltip('ترتيب الردود'));
      await t.pumpAndSettle();
      expect(
        t.getTopLeft(find.byKey(const ValueKey('t0-r2'))).dy,
        lessThan(t.getTopLeft(find.byKey(const ValueKey('t0-r1'))).dy),
      );
      expect(before.first.id, 't0-r0');
      await _tap(t, find.byTooltip('ترتيب الردود'));
      expect(find.text('الأكثر فائدة'), findsNothing);
      await _tap(t, find.text('الأقدم'));
      await t.ensureVisible(find.byTooltip('ترتيب الردود'));
      await t.pumpAndSettle();
      expect(
        t.getTopLeft(find.byKey(const ValueKey('t0-r0'))).dy,
        lessThan(t.getTopLeft(find.byKey(const ValueKey('t0-r1'))).dy),
      );
    },
  );

  for (final fromCard in [false, true]) {
    testWidgets('Publishing reveals the new reply with fromCard=$fromCard', (
      t,
    ) async {
      await _showThread(
        t,
        deep: true,
        width: 390,
        focus: fromCard ? null : 't0-r2',
      );
      if (fromCard) {
        await _tap(t, find.byTooltip('ترتيب الردود'));
        await _tap(t, find.text('الأحدث'));
        await _tap(t, find.byTooltip('أول النقاش'));
      }
      await _tap(
        t,
        fromCard
            ? find.text('الردود  20')
            : find.byKey(const ValueKey('reply')),
      );
      const message = 'حاول تحدد وقت محدد يوميًا للتعلّم';
      await t.enterText(find.byKey(const ValueKey('post-body')), message);
      await _tap(t, find.byKey(const ValueKey('publish')));
      expect(t.widget<EntryCard>(_focus).post.body, message);
      expect(find.text(message).hitTestable(), findsOneWidget);
    });
  }

  testWidgets('The composer indicator only reflects this discussion', (
    t,
  ) async {
    final container = await _showThread(t);
    final drafts = container.read(draftsProvider.notifier);
    const draft = (kind: 'reply', topic: 'work', body: 'مسودة');
    await drafts.save('another', draft);
    await t.pumpAndSettle();
    expect(find.text('اكتب ردّك'), findsOneWidget);
    await drafts.save('t0', draft);
    await t.pumpAndSettle();
    expect(find.text('كمّل ردّك'), findsOneWidget);
    await drafts.remove('t0');
    await t.pumpAndSettle();
    expect(find.text('اكتب ردّك'), findsOneWidget);
  });
}
