import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/cloud/moderation/report_dialog.dart';
import 'package:ghareeb/cloud/moderation/review_queue.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';

final _member = Member.fromJson({
  'id': 'b',
  'name': 'اسم مستعار',
  'created_at': '2026-01-01',
  'avatar': 1,
  'points': 25,
});
final _post = Entry.fromJson({
  'id': 'a',
  'body': 'المشاركة',
  'author_id': 'b',
  'topic': 'work',
  'kind': 'ask',
  'created_at': '2026-01-01',
  'helpful': 1,
  'voted': false,
});

class _Repo implements CommunityRepository {
  @override
  bool demo = false;
  bool moderator = true;
  Json? last;
  int calls = 0;
  @override
  Future<Json> load() async => {
    'moderator': moderator,
    'reports': last != null
        ? <Json>[]
        : <Json>[
            {
              'id': 'r',
              'author_name': 'اسم',
              'body': 'مشاركة تجريبية',
              'reason': 'تجربة',
              'created_at': '2026-01-01',
            },
          ],
  };
  @override
  Future<void> mutate(String name, Json params) async {
    calls++;
    last = {'name': name, ...params};
  }
}

Future<void> _mount(WidgetTester tester, _Repo repo, Widget child) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 540);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [repositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        theme: ghareebTheme(false),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  for (final demo in [false, true]) {
    testWidgets('Report limit, reason, delivery in demo=$demo', (tester) async {
      final repo = _Repo()..demo = demo;
      await _mount(
        tester,
        repo,
        Consumer(
          builder: (c, ref, _) {
            ref.watch(communityProvider);
            return TextButton(
              onPressed: () => showPostReport(c, _post, _member),
              child: const Text('open'),
            );
          },
        ),
      );
      await _tap(tester, find.text('open'));
      await _tap(tester, find.byKey(const ValueKey('report-pii')));
      final field = find.byKey(const ValueKey('report-note'));
      final submit = find.byKey(const ValueKey('report-submit'));
      expect(
        tester.widget<Text>(find.textContaining(' / 200')).textDirection,
        TextDirection.ltr,
      );
      await tester.enterText(field, '🥲' * 200);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.enterText(field, 'تجربة');
      await tester.pumpAndSettle();
      await _tap(tester, submit);
      expect(tester.takeException(), isNull);
      expect(repo.last, {
        'name': 'gh_report',
        'p_post': 'a',
        'p_reason': 'كشف هوية أو بيانات شخصية\nتجربة',
      });
      expect(
        find.textContaining(demo ? 'على جهازك بس' : 'وصل البلاغ'),
        findsOneWidget,
      );
    });
  }
  testWidgets('Moderator controls are gated', (tester) async {
    final repo = _Repo()..moderator = false;
    await _mount(tester, repo, const ReviewQueue());
    expect(find.text('مشاركة تجريبية'), findsNothing);
    expect(find.textContaining('للمشرفين فقط'), findsOneWidget);
  });
  for (final action in ['dismiss', 'hide', 'suspend']) {
    testWidgets('Moderator confirms $action', (tester) async {
      final repo = _Repo();
      await _mount(tester, repo, const ReviewQueue());
      final button = find.byKey(ValueKey('review-r-$action'));
      await _tap(tester, button);
      await _tap(tester, find.text('إلغاء'));
      expect(repo.calls, 0);
      await _tap(tester, button);
      await _tap(tester, find.byKey(const ValueKey('review-confirm')));
      expect(tester.takeException(), isNull);
      expect(repo.calls, 1);
      expect(repo.last, {
        'name': 'gh_review',
        'p_report': 'r',
        'p_action': action,
      });
      expect(find.textContaining('لا توجد بلاغات'), findsOneWidget);
    });
  }
}
