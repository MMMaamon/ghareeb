import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/entry_card.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'widget_helpers.dart';

class _ServerSnapshot extends Fake implements CommunityRepository {
  _ServerSnapshot(this.board);
  final Json board;

  @override
  bool get demo => false;

  @override
  Future<Json> load() async => board;
}

void _expectNoRanking() {
  for (final label in [
    'نقطة سمعة',
    'الأكثر فائدة',
    'صوت موثوق',
    'صاحب خبرة',
    'مساند',
    'عضو جديد',
    'مفيد  ',
  ]) {
    expect(find.textContaining(label), findsNothing);
  }
  expect(find.byType(LinearProgressIndicator), findsNothing);
}

Future<void> _scrollProfile(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    320,
    scrollable: find
        .descendant(of: key('profile-list'), matching: find.byType(Scrollable))
        .first,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  for (final w in [320.0, 390.0, 880.0, 1280.0]) {
    testWidgets('Feed, threads and profile work at $w', (t) async {
      await launch(t, w);
      expect(find.text('ساحة النقاش'), findsOneWidget);
      expect(find.byType(EntryCard), findsWidgets);
      expect(find.text('البلاغات'), findsNothing);
      _expectNoRanking();
      await press(t, find.textContaining('إزاي أغيّر مجالي'));
      expect(find.byType(ThreadPage), findsOneWidget);
      _expectNoRanking();
      await press(t, key('reply'));
      await t.enterText(key('post-body'), 'ابدأ بمشروع صغير وكمل خطوة كل يوم');
      await press(t, key('publish'));
      expect(find.text('ابدأ بمشروع صغير وكمل خطوة كل يوم'), findsOneWidget);
      await press(t, find.byType(BackButton));
      await t.pumpAndSettle();
      await press(t, find.text('شخصيتي'));
      _expectNoRanking();
      expect(find.text('أثرك في الناس'), findsOneWidget);
      await _scrollProfile(t, key('discovery-toggle'));
      expect(t.widget<Switch>(key('discovery-toggle')).value, isFalse);
      await _scrollProfile(t, find.text('الخصوصية والحظر'));
      expect(find.text('الخصوصية والحظر'), findsOneWidget);
    });
  }
  testWidgets('Join, screen contacts, publish and search', (t) async {
    final db = await launch(t, 1280, join: false);
    await t.enterText(key('birth'), '12051990');
    await press(t, key('enter'));
    final before = (await db.load())['posts'] as List<dynamic>;
    await press(t, key('create'));
    await t.enterText(key('post-body'), 'رقمي ٠١٠١٢٣٤٥٦٧٨');
    await press(t, key('publish'));
    expect(find.textContaining('احذف أرقام'), findsOneWidget);
    await t.enterText(key('post-body'), 'إزاي أتعلم رسم الشخصيات؟');
    await press(t, key('publish'));
    final ownCard = find.ancestor(
      of: find.text('إزاي أتعلم رسم الشخصيات؟'),
      matching: find.byType(EntryCard),
    );
    expect(ownCard, findsOneWidget);
    expect(
      find.descendant(of: ownCard, matching: find.text('كلامك أثّر فيّ')),
      findsNothing,
    );
    expect((await db.load())['posts'], hasLength(before.length + 1));
    await t.enterText(key('search'), 'رسم الشخصيات');
    await t.pumpAndSettle();
    expect(find.byType(EntryCard), findsOneWidget);
  });
  testWidgets('Appreciate, bookmark, block and undo from profile', (t) async {
    await launch(t, 390);
    await press(t, key('impact-post:t0'));
    await press(t, key('impact-choice-understood'));
    expect(find.text('حسّيت إنك فاهمني'), findsOneWidget);
    await press(t, find.byTooltip('حفظ'));
    await press(t, find.text('المحفوظات'));
    expect(find.byType(EntryCard), findsOneWidget);
    await press(t, find.byTooltip('خيارات المشاركة'));
    await press(t, find.text('حظر الشخصية'));
    await press(t, find.text('تأكيد الحظر'));
    expect(find.byType(EntryCard), findsNothing);
    await press(t, find.text('شخصيتي'));
    await _scrollProfile(t, find.text('إلغاء الحظر'));
    await press(t, find.text('إلغاء الحظر'));
    await press(
      t,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('إلغاء الحظر'),
      ),
    );
    await press(t, find.text('المحفوظات'));
    expect(find.byType(EntryCard), findsOneWidget);
  });
  testWidgets('Report tab follows moderation privileges on legacy servers', (
    t,
  ) async {
    final demo = await launch(t, 390);
    final repo = _ServerSnapshot(
      await demo.load()
        ..remove('scenario')
        ..['moderator'] = true,
    );
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          localStoreProvider.overrideWithValue(demo.prefs),
        ],
        child: const GhareebApp(),
      ),
    );
    await t.pumpAndSettle();
    _expectNoRanking();
    expect(find.text('لو مكانك'), findsNothing);
    expect(find.text('كلامك أثّر فيّ'), findsNothing);
    final scope = ProviderScope.containerOf(
      t.element(key('create')),
      listen: false,
    );
    await press(t, find.text('البلاغات'));
    expect(find.textContaining('لا توجد بلاغات'), findsOneWidget);
    repo.board['moderator'] = false;
    await scope.read(communityProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(find.text('البلاغات'), findsNothing);
    expect(find.text('ساحة النقاش'), findsOneWidget);
  });
  testWidgets('Small screen with larger type', (t) async {
    await launch(t, 320, scale: 1.35);
    await t.drag(find.text('ساحة النقاش'), const Offset(0, -500));
    await t.pumpAndSettle();
    expect(find.byType(EntryCard), findsWidgets);
    _expectNoRanking();
    await press(t, find.text('شخصيتي'));
    await _scrollProfile(t, find.text('الخصوصية والحظر'));
    expect(t.takeException(), isNull);
  });
}
