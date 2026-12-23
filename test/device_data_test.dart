import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/drafts.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/preferences.dart';
import 'package:ghareeb/privacy/demo_boundary.dart';
import 'package:ghareeb/privacy/device_data.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'demo_migration_test.dart' show legacyBoard, v1, v2;
import 'demo_test.dart' show fails;
import 'widget_helpers.dart';

const _keep = {
  'ghareeb.appearance': 'dark',
  'ghareeb.cloud.myhost.installation.saved.me': <String>['a'],
  'ghareeb.saved.other': <String>['b'],
  'ghareeb.local.test.session': 'untouched',
  'other-app': 'data',
};
const _drafts = 'ghareeb.drafts.v1.me';

Map<String, Object> _seed() => {
  ..._keep,
  v1: legacyBoard(),
  'ghareeb.saved.me': <String>['t1'],
  'ghareeb.topics.me': <String>['work'],
  'ghareeb.activity.read.me': <String>['t-1'],
  'ghareeb.demo.damaged': 'broken',
  _drafts: jsonEncode([
    {'parent': null, 'body': 'نص مسودة خاص', 'topic': 'work', 'kind': 'ask'},
  ]),
};

class _Store extends Fake implements SharedPreferences {
  _Store(this.data);
  final Map<String, Object> data;
  String? ignore;
  bool claimSuccess = true;
  Completer<void>? delay;
  final started = Completer<void>();

  @override
  Object? get(String key) => data[key];

  @override
  Future<void> reload() async {}

  @override
  Future<bool> remove(String key) async {
    if (key == ignore) return claimSuccess;
    if (!started.isCompleted) started.complete();
    await delay?.future;
    data.remove(key);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late DemoRepository repo;
  late DeviceDataSummary data;
  setUpAll(loadFonts);
  setUp(() async {
    SharedPreferences.setMockInitialValues(_seed());
    prefs = await SharedPreferences.getInstance();
    repo = DemoRepository(prefs);
    await repo.mutate('gh_discovery', {'p_enabled': true});
    data = await repo.deviceData();
  });

  test(
    'Inventory counts own data including hidden threads, no fixture metrics',
    () {
      expect(data.posts, 1);
      expect(data.replies, 1);
      expect(data.reports, 1);
      expect(data.blocked, 1);
      expect(data.impacts, 0);
      expect(data.answers, 0);
      expect(data.snapshots, 3);
    },
  );

  test(
    'Erase includes all backups, secondary data and only this demo',
    () async {
      await repo.eraseDeviceData(data);
      await prefs.reload();
      expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, _keep);
      final fresh = DemoRepository(prefs);
      expect((await fresh.load())['me'], isNull);
      expect(fresh.canRestore, isFalse);
      await expectLater(fresh.restorePrevious(), fails('gh_corrupt'));
      await expectLater(fresh.deviceData(), fails('gh_forbidden'));
      await expectLater(repo.mutate('gh_join', {}), fails('gh_forbidden'));
      await expectLater(repo.eraseDeviceData(data), fails('gh_forbidden'));
    },
  );

  test(
    'Stale confirmation cannot erase new content or another session',
    () async {
      await expectLater(
        DemoRepository(prefs).eraseDeviceData(data),
        fails('gh_forbidden'),
      );
      await prefs.setString(_drafts, 'newer');
      await expectLater(repo.eraseDeviceData(data), fails('gh_changed'));
      expect(prefs.getString(_drafts), 'newer');
      final updated = await repo.deviceData();
      final write = repo.mutate('gh_discovery', {'p_enabled': false});
      await expectLater(repo.eraseDeviceData(updated), fails('gh_changed'));
      await write;
      expect((await repo.load())['discoverable'], isFalse);
      expect(prefs.getString(v1), isNotNull);
    },
  );

  test(
    'Pending preference write rejects removal and cannot race a retry',
    () async {
      final delay = Completer<bool>();
      final writing = persistPreference(prefs, () => delay.future);
      await expectLater(repo.eraseDeviceData(data), fails('gh_busy'));
      expect(prefs.getString(v1), isNotNull);
      delay.complete(true);
      await writing;
      await repo.eraseDeviceData(data);
      expect(prefs.get(v2), isNull);
    },
  );

  test('A preference write started during removal is rejected', () async {
    final store = _Store({for (final k in prefs.getKeys()) k: prefs.get(k)!})
      ..delay = Completer<void>();
    final db = DemoRepository(store);
    final erase = db.eraseDeviceData(await db.deviceData());
    await store.started.future;
    await expectLater(
      persistPreference(store, () async => fail('Late write')),
      fails('gh_busy'),
    );
    store.delay!.complete();
    await erase;
    expect(store.data, _keep);
  });

  for (final success in [false, true]) {
    test(
      'Backup removal returning $success cannot delete current if readback fails',
      () async {
        final store =
            _Store({for (final k in prefs.getKeys()) k: prefs.get(k)!})
              ..ignore = '$v2.previous'
              ..claimSuccess = success;
        final db = DemoRepository(store);
        await expectLater(
          db.eraseDeviceData(await db.deviceData()),
          fails('gh_store'),
        );
        expect(store.get(v2), prefs.get(v2));
        expect(store.get('$v2.previous'), isNotNull);
        store.ignore = null;
        await db.eraseDeviceData(await db.deviceData());
        expect(store.data, _keep);
      },
    );
  }

  testWidgets('No reset option without an isolated demo boundary', (t) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [repositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: DeviceDataButton()),
      ),
    );
    expect(key('device-data'), findsNothing);
  });

  for (final width in [320.0, 1280.0]) {
    testWidgets('Review, cancel, erase and start afresh in Arabic at $width', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 850);
      t.platformDispatcher.textScaleFactorTestValue = width < 360 ? 1.35 : 1;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(DemoBoundary(store: prefs));
      await t.pumpAndSettle();
      await press(t, find.text('شخصيتي'));
      final scroll = find
          .descendant(
            of: key('profile-list'),
            matching: find.byType(Scrollable),
          )
          .first;
      await t.scrollUntilVisible(key('device-data'), 240, scrollable: scroll);
      await press(t, key('device-data'));
      expect(find.text('البلاغات المحلية'), findsOneWidget);
      expect(find.text('نص مسودة خاص'), findsNothing);
      await press(t, key('erase-device-data'));
      await press(t, find.text('إلغاء'));
      expect(prefs.getString(v2), isNotNull);
      expect(prefs.getString(v1), isNotNull);
      await press(t, key('erase-device-data'));
      await press(t, key('confirm-erase'));
      expect(find.text('جرّب غريب'), findsOneWidget);
      expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, _keep);
      await t.enterText(find.byType(TextField).first, '15041995');
      await press(t, find.text('جرّب غريب'));
      expect(find.text('لو مكانك'), findsOneWidget);
      final scope = ProviderScope.containerOf(
        t.element(find.text('لو مكانك')),
        listen: false,
      );
      expect(scope.read(draftsProvider), isEmpty);
      expect(scope.read(savedProvider), isEmpty);
      expect(scope.read(communityProvider).requireValue.discoverable, isFalse);
      expect(t.takeException(), isNull);
    });
  }
}
