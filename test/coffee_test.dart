import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/coffee/coffee.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

class _Connected implements CommunityRepository {
  _Connected(this.db);
  final DemoRepository db;
  @override
  bool get demo => false;
  @override
  Future<Json> load() => db.load();
  @override
  Future<void> mutate(String name, Json params) =>
      throw StateError('Remote write');
}

Future<DemoRepository> _launch(WidgetTester t, {bool live = false}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(320, 650);
  t.platformDispatcher.textScaleFactorTestValue = 1.5;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final db = DemoRepository(await SharedPreferences.getInstance());
  await db.mutate('gh_join', {
    'p_birth': '1996-04-05',
    'p_avatar': 2,
    'p_alias': aliases[2],
  });
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(live ? _Connected(db) : db),
      ],
      child: MaterialApp(
        theme: ghareebTheme(true),
        supportedLocales: const [Locale('ar')],
        locale: const Locale('ar'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const Scaffold(body: SafeArea(child: CoffeeButton())),
      ),
    ),
  );
  await t.pumpAndSettle();
  return db;
}

Future<void> _join(WidgetTester t) async {
  await press(t, key('coffee-open'));
  expect(find.byType(TextField), findsNothing);
  expect(key('coffee-m3'), findsNothing);
  expect(t.widget<FilledButton>(key('coffee-join')).onPressed, isNull);
  await press(t, key('coffee-consent'));
  await press(t, key('coffee-join'));
  expect(key('coffee-text-own'), findsOneWidget);
}

Future<void> _add(WidgetTester t, String id, String text) async {
  await t.enterText(key('coffee-text-$id'), text);
  await t.pumpAndSettle();
  await press(t, key('coffee-add-$id'));
}

void main() {
  setUpAll(loadFonts);
  testWidgets('Coffee is unavailable for a connected member', (t) async {
    await _launch(t, live: true);
    expect(key('coffee-open'), findsNothing);
  });
  if (!coffeeEnabled) {
    testWidgets('Compile-time opt out removes entry from the demo', (t) async {
      await _launch(t);
      expect(key('coffee-open'), findsNothing);
    });
    return;
  }

  testWidgets('Consent, local filters, replies and leaving at large text', (
    t,
  ) async {
    final db = await _launch(t);
    final before = {for (final k in db.prefs.getKeys()) k: db.prefs.get(k)};
    await _join(t);
    await _add(t, 'own', 'ابعتيلي على ٠١٢٣٤٥٦٧٨٩');
    expect(
      find.text(errorText(const CommunityError('gh_contact'))),
      findsOneWidget,
    );
    await _add(t, 'own', 'أنا جنبك لو محتاج تحكي');
    expect(find.text('أنا جنبك لو محتاج تحكي'), findsOneWidget);
    await press(t, key('coffee-reply-m3'));
    await _add(t, 'm3', 'يا حمار');
    expect(
      find.text(errorText(const CommunityError('gh_abuse'))),
      findsOneWidget,
    );
    await _add(t, 'm3', 'حبيت الاقتراح');
    expect(find.text('حبيت الاقتراح'), findsOneWidget);
    await press(t, key('coffee-more-m3'));
    await press(t, key('coffee-report-m3'));
    await press(t, find.text('إساءة'));
    expect(find.textContaining('بلاغ مؤقت'), findsOneWidget);
    expect(find.text('حبيت الاقتراح'), findsNothing);
    expect(key('coffee-reply-m3'), findsNothing);
    await press(t, key('coffee-leave'));
    await press(t, key('coffee-confirm-leave'));
    await _join(t);
    expect(find.textContaining('بلاغ مؤقت'), findsNothing);
    expect(find.text('أنا جنبك لو محتاج تحكي'), findsNothing);
    expect(key('coffee-reply-m3'), findsOneWidget);
    expect({
      for (final k in db.prefs.getKeys()) k: db.prefs.get(k),
    }, equals(before));
  });

  testWidgets('Blocks from both directions apply to the same member', (
    t,
  ) async {
    final db = await _launch(t);
    final ref = ProviderScope.containerOf(t.element(find.byType(CoffeeButton)));
    await ref.read(communityProvider.notifier).block('m0', true);
    await t.pumpAndSettle();
    await _join(t);
    expect(key('coffee-m0'), findsNothing);
    await press(t, key('coffee-reply-m3'));
    await _add(t, 'm3', 'رد على المشارك');
    await press(t, key('coffee-more-m3'));
    await press(t, key('coffee-block-m3'));
    await press(t, find.text('تأكيد الحظر'));
    expect(key('coffee-m3'), findsNothing);
    expect(find.text('رد على المشارك'), findsNothing);
    expect(key('coffee-m5'), findsOneWidget);
    final board = Community.fromJson(await db.load());
    expect(board.members, isNot(contains('m3')));
    expect(board.blocked.map((m) => m.id), containsAll(['m3', 'm0']));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await _join(t);
    expect(key('coffee-m3'), findsNothing);
  });
}
