import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/appeals/entry.dart';
import 'package:ghareeb/appeals/repository.dart';
import 'package:ghareeb/cloud/community.dart';
import 'package:ghareeb/cloud/participation.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/ghareeb_app.dart';
import 'package:ghareeb/mobile/config.dart';
import 'package:ghareeb/mobile/project_check.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import 'demo_test.dart' show fails;
import 'project_isolation_test.dart' show config, marker, ready;
import 'widget_helpers.dart';

const _sample = {
  'id': 'case',
  'target': 'message',
  'action': 'suspend',
  'created_at': '2026-12-17T03:00:00Z',
  'reason': 'برجاء إعادة النظر في القرار',
  'body': 'نص محل المراجعة',
  'reporter': 'DO-NOT-SHOW',
};

class _Board implements CommunityRepository {
  @override
  bool demo = false;
  bool moderator = true;
  String? error;

  @override
  Future<Json> load() async {
    if (error != null) throw CommunityError(error!);
    return {
      'me': {
        'id': 'me',
        'name': 'قط هادئ',
        'avatar': 2,
        'points': 0,
        'created_at': '2026-01-01',
      },
      'moderator': moderator,
      'pilot': false,
    };
  }

  @override
  Future<void> mutate(String name, Json params) => throw StateError(name);
}

class _Cases implements AppealsRepository {
  String status = 'available';
  int reads = 0;
  bool fail = false;
  bool issued = false;
  Completer<void>? hold;
  final sent = <String>[];
  final actions = <AppealDecision>[];

  @override
  Future<List<AppealCase>> mine() async {
    reads++;
    if (fail) throw const CommunityError('gh_unavailable');
    return [
      AppealCase.mine({
        ..._sample,
        'status': status,
        if (status != 'available') 'submitted_at': '2026-12-17T04:00:00Z',
        if (status == 'overturned') 'resolved_at': '2026-12-17T07:00:00Z',
      }),
    ];
  }

  @override
  Future<List<AppealCase>> queue() async {
    reads++;
    if (fail) throw const CommunityError('gh_forbidden');
    return [
      if (!issued) AppealCase.review({..._sample, 'status': 'pending'}),
    ];
  }

  @override
  Future<void> submit(String id, String reason) async {
    if (reason.contains('@')) throw const CommunityError('gh_contact');
    sent.add(reason);
    if (hold != null) await hold!.future;
    status = 'pending';
  }

  @override
  Future<void> decide(String id, AppealDecision decision) async {
    actions.add(decision);
    issued = true;
  }
}

Future<ProviderContainer> _mount(
  WidgetTester t,
  _Board board,
  _Cases? cases, {
  bool gate = false,
}) async {
  t.view.physicalSize = const Size(320, 705);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = 1.35;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  final store = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      localStoreProvider.overrideWithValue(store),
      repositoryProvider.overrideWithValue(board),
      if (cases != null) appealsProvider.overrideWithValue(cases),
    ],
  );
  addTearDown(container.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: gate
          ? const GhareebApp()
          : MaterialApp(
              theme: ghareebTheme(true),
              locale: const Locale('ar'),
              supportedLocales: const [Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const Scaffold(
                body: SingleChildScrollView(child: AppealEntry()),
              ),
            ),
    ),
  );
  await t.pumpAndSettle();
  return container;
}

void main() {
  setUpAll(loadFonts);

  test(
    'reviewer sees the original Arabic choice on a late calendar upgrade',
    () {
      final row = presentModerationContent({
        ..._sample,
        'target': 'answer',
        'status': 'pending',
        'day_id': '2026-12-24',
        'fortnight_since': '2026-12-26',
        'option_id': 'ask',
        'body': 'بهدوء',
      });
      final evidence = AppealCase.review(row).evidence;
      expect(evidence?.body, 'لو مكانك · الخروجة\nأسأله إيه يناسبه\nبهدوء');
      expect(AppealCase.mine(row).evidence, isNull);
    },
  );

  test('only the explicit local marker enables appeal entry', () async {
    for (final (local, flag, allowed) in [
      (true, true, true),
      (true, null, false),
      (false, true, false),
      (true, 'true', false),
    ]) {
      final mock = MockClient(
        (request) async => http.Response(
          jsonEncode(
            request.method == 'POST'
                ? {...marker, if (flag != null) 'appeals': flag}
                : ready,
          ),
          200,
        ),
      );
      final features = await checkProject(
        config(url: local ? ProjectConfig.localUrl : null, local: local),
        debug: true,
        client: mock,
      );
      expect(features.localAppeals, allowed);
      mock.close();
    }
  });

  test(
    'transport enforces account continuity, payload and history privacy',
    () async {
      String? account = 'first';
      final calls = <(String, Json)>[];
      final client = SupabaseClient(
        ProjectConfig.localUrl,
        'sb_publishable_fixture',
        accessToken: () async => 'fixture',
        httpClient: MockClient((request) async {
          final name = request.url.pathSegments.last;
          calls.add((name, jsonDecode(utf8.decode(request.bodyBytes)) as Json));
          if (name == 'gh_appeal' || name == 'gh_decide_appeal') {
            return http.Response('', 204, request: request);
          }
          if (calls.length > 4) account = 'second';
          return http.Response.bytes(
            utf8.encode(
              jsonEncode([
                {..._sample, 'status': 'pending'},
              ]),
            ),
            200,
            request: request,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      addTearDown(client.dispose);
      final service = PilotAppeals(
        RemoteCommunity(client),
        'first',
        () => account,
      );
      expect((await service.mine()).single.evidence, isNull);
      expect((await service.queue()).single.evidence?.body, _sample['body']);
      await service.submit('case', '  سبب  ');
      await service.decide('case', AppealDecision.overturn);
      expect(calls.map((c) => c.$1), [
        'gh_my_cases',
        'gh_appeal_queue',
        'gh_appeal',
        'gh_decide_appeal',
      ]);
      expect(calls[2].$2, {'p_case': 'case', 'p_reason': 'سبب'});
      expect(calls[3].$2, {'p_case': 'case', 'p_decision': 'overturn'});
      await expectLater(service.submit('case', '   '), fails('gh_invalid'));
      await expectLater(
        service.submit('case', 'نّ' * 141),
        fails('gh_invalid'),
      );
      await expectLater(service.queue(), fails('gh_phone'));
      await expectLater(
        service.decide('case', AppealDecision.uphold),
        fails('gh_phone'),
      );
      expect(calls.length, 5);
    },
  );

  for (final mode in ['demo', 'no extension', 'failed binding']) {
    testWidgets('appeals stay hidden for $mode', (t) async {
      final cases = _Cases();
      final board = _Board()
        ..demo = mode == 'demo'
        ..error = mode == 'failed binding' ? 'gh_phone' : null;
      await _mount(t, board, mode == 'no extension' ? null : cases);
      expect(key('my-appeals'), findsNothing);
      expect(key('open-appeal-queue'), findsNothing);
      expect(cases.reads, 0);
    });
  }

  testWidgets('suspended member can appeal once without board access', (
    t,
  ) async {
    final cases = _Cases();
    await _mount(t, _Board()..error = 'gh_suspended', cases, gate: true);
    expect(key('open-appeal-queue'), findsNothing);
    await press(t, key('my-appeals'));
    expect(find.text(_sample['body']!), findsNothing);
    expect(find.text(_sample['reason']!), findsNothing);
    await press(t, key('appeal-start-case'));
    final submit = key('appeal-confirm');
    expect(t.widget<FilledButton>(submit).onPressed, isNull);
    await t.enterText(key('appeal-reason'), 'نّ' * 141);
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(submit).onPressed, isNull);
    await t.enterText(key('appeal-reason'), '@تجربة');
    await press(t, submit);
    expect(find.textContaining('احذف أرقام التواصل'), findsOneWidget);
    await t.enterText(key('appeal-reason'), '  راجع القرار  ');
    await t.pumpAndSettle();
    cases.hold = Completer<void>();
    await t.ensureVisible(submit);
    await t.pumpAndSettle();
    await t.tap(submit);
    await t.tap(submit);
    await t.pump();
    expect(cases.sent, ['راجع القرار']);
    cases.hold!.complete();
    await t.pumpAndSettle();
    expect(find.text('الاعتراض في انتظار المراجعة'), findsOneWidget);
    expect(key('appeal-start-case'), findsNothing);
    cases.status = 'overturned';
    await press(t, find.byTooltip('تحديث القرارات'));
    expect(find.text('تم إلغاء القرار بعد المراجعة'), findsOneWidget);
    expect(cases.sent, hasLength(1));
    expect(t.takeException(), isNull);
  });

  testWidgets('ordinary member can retry personal cases but never read queue', (
    t,
  ) async {
    final cases = _Cases()..fail = true;
    await _mount(t, _Board()..moderator = false, cases);
    expect(key('open-appeal-queue'), findsNothing);
    await press(t, key('my-appeals'));
    expect(find.textContaining('الاعتراضات مش متاحة'), findsOneWidget);
    cases.fail = false;
    await press(t, find.text('إعادة المحاولة'));
    expect(key('appeal-start-case'), findsOneWidget);
    expect(cases.reads, 2);
  });

  for (final decision in AppealDecision.values) {
    testWidgets('second moderator must confirm ${decision.name}', (t) async {
      final cases = _Cases();
      await _mount(t, _Board(), cases);
      expect(cases.reads, 0);
      await press(t, key('open-appeal-queue'));
      expect(find.text(_sample['body']!), findsOneWidget);
      expect(find.text(_sample['reason']!), findsOneWidget);
      expect(find.text(_sample['reporter']!), findsNothing);
      final action = key('appeal-${decision.name}-case');
      await press(t, action);
      await press(t, find.text('رجوع'));
      expect(cases.actions, isEmpty);
      await press(t, action);
      await press(t, key('appeal-confirm'));
      expect(cases.actions, [decision]);
      expect(find.textContaining('مفيش اعتراضات'), findsOneWidget);
      expect(find.text(_sample['body']!), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('lost reviewer access removes evidence and decision control', (
    t,
  ) async {
    final cases = _Cases();
    final board = _Board();
    final container = await _mount(t, board, cases);
    await press(t, key('open-appeal-queue'));
    await press(t, key('appeal-uphold-case'));
    board.moderator = false;
    await container.read(communityProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(key('appeal-confirm'), findsNothing);
    await press(t, find.text('رجوع'));
    expect(find.text(_sample['body']!), findsNothing);
    expect(cases.actions, isEmpty);
    expect(cases.reads, 1);
  });
}
