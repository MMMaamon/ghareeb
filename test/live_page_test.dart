import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/demo.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/live/entry.dart';
import 'package:ghareeb/live/wire.dart';
import 'package:ghareeb/privacy/session_mode.dart';
import 'package:ghareeb/relay/codes.dart';
import 'package:ghareeb/scenarios/catalog.dart';
import 'package:ghareeb/sharing/challenge.dart';
import 'package:ghareeb/sharing/quick_round.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_helpers.dart';

class _Room implements PairWire {
  CardCode? invitation, prediction;
  bool host = false,
      closed = false,
      shared = false,
      partner = false,
      received = false,
      disposed = false;
  int starts = 0;
  @override
  Future<PairReply> create(String code) async {
    starts++;
    host = true;
    invitation = CardCode.parse(code)!;
    expect(invitation!.optionId, isNull);
    return PairReply(
      state: 'waiting',
      pin: '013582',
      token: 'a' * 64,
      seconds: 300,
    );
  }

  @override
  Future<PairReply> join(String pin) async {
    starts++;
    expect(pin, '013582');
    invitation = CardCode.invite(scenarios.first);
    return PairReply(
      state: 'joined',
      code: invitation!.digits,
      token: 'b' * 64,
      seconds: 280,
    );
  }

  @override
  Future<PairReply> guess(String token, String code) async {
    prediction = CardCode.parse(code)!;
    expect(prediction!.optionId, 'change');
    return const PairReply(state: 'guessed', seconds: 240);
  }

  @override
  Future<PairReply> poll(String token) async {
    if (host) {
      if (received) return const PairReply(state: 'delivered', seconds: 190);
      if (shared) return const PairReply(state: 'revealed', seconds: 195);
      if (!partner) {
        return const PairReply(state: 'waiting', seconds: 290, pin: '013582');
      }
      prediction = invitation!.guess('change');
      return PairReply(
        state: 'guessed',
        code: prediction!.digits,
        seconds: 210,
      );
    }
    if (prediction == null) {
      return PairReply(state: 'joined', code: invitation!.digits, seconds: 267);
    }
    if (!shared) return const PairReply(state: 'guessed', seconds: 220);
    return PairReply(
      state: 'revealed',
      code: prediction!.reveal('ask').digits,
      seconds: 200,
    );
  }

  @override
  Future<PairReply> reveal(
    String token,
    String code, {
    required bool consent,
  }) async {
    expect(consent, isTrue);
    expect(code, prediction!.reveal('ask').digits);
    shared = true;
    return const PairReply(state: 'revealed', seconds: 200);
  }

  @override
  Future<PairReply> close(String token) async {
    closed = true;
    return const PairReply(state: 'closed', seconds: 0);
  }

  @override
  void dispose() {
    disposed = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  Future<_Room> mount(
    WidgetTester t, {
    bool host = false,
    bool trial = true,
    bool quick = false,
  }) async {
    final room = _Room();
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({});
    final db = DemoRepository(
      await SharedPreferences.getInstance(),
      clock: () => DateTime(2026, 12, 17),
    );
    if (host) {
      await db.mutate('gh_join', {
        'p_birth': '1996-04-05',
        'p_avatar': 2,
        'p_alias': aliases[2],
      });
      await db.mutate('gh_answer_scenario', {
        'p_day': '2026-12-17',
        'p_option': 'ask',
        'p_note': 'خاص جداً',
      });
    }
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(db),
          sessionControlsProvider.overrideWithValue((
            temporary: trial,
            trialOnly: trial,
            change: () {},
          )),
          wireFactoryProvider.overrideWithValue(() => room),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ghareebTheme(host),
          home: Scaffold(
            body: Consumer(
              builder: (_, ref, _) {
                ref.watch(communityProvider);
                return Center(
                  child: host
                      ? ChallengeButton(
                          scenario: scenarios.first,
                          dayId: '2026-12-17',
                          optionId: 'ask',
                        )
                      : quick
                      ? const QuickRoundButton()
                      : const LiveJoin(),
                );
              },
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    return room;
  }

  testWidgets(
    'temporary guest opens a host room only after both confirmations',
    (t) async {
      final room = await mount(t, quick: true);
      await press(t, key('quick-open'));
      await press(t, key('quick-card-outing'));
      await press(t, key('quick-option-ask'));
      await press(t, key('quick-consent'));
      await press(t, key('quick-confirm'));
      await press(t, key('live-host'));
      expect(room.starts, 0);
      expect(t.widget<FilledButton>(key('live-submit')).onPressed, isNull);
      await press(t, key('live-consent'));
      await press(t, key('live-submit'));
      expect(room.starts, 1);
      expect(room.invitation!.optionId, isNull);
      expect(find.text('013 582'), findsOneWidget);
      await press(t, key('live-exit'));
      expect(room.closed, isTrue);
      await press(t, find.text('إلغاء'));
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    },
    skip: !liveEnabled || !quickRoundEnabled,
  );
  testWidgets('never offer network pairing in a persistent session', (t) async {
    final room = await mount(t, trial: false);
    expect(key('live-join'), findsNothing);
    expect(room.starts, 0);
  });
  testWidgets(
    'live host uses a fresh disclosure checkbox and closes the game',
    (t) async {
      final room = await mount(t, host: true);
      await press(t, key('challenge-2026-12-17'));
      await press(t, key('live-host'));
      expect(room.starts, 0);
      expect(t.widget<FilledButton>(key('live-submit')).onPressed, isNull);
      await press(t, key('live-consent'));
      await press(t, key('live-submit'));
      expect(find.text('013 582'), findsOneWidget);
      room.partner = true;
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(key('live-pin'), findsNothing);
      expect(find.text('خاص جداً'), findsNothing);
      expect(t.widget<FilledButton>(key('live-submit')).onPressed, isNull);
      expect(room.shared, isFalse);
      await press(t, key('live-consent'));
      await press(t, key('live-submit'));
      expect(room.shared, isTrue);
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(key('live-pending'), findsOneWidget);
      expect(key('live-delivered'), findsNothing);
      room.received = true;
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(find.text('النتيجة وصلت لجهاز صاحبك'), findsOneWidget);
      expect(key('after-round-toggle'), findsOneWidget);
      await press(t, key('live-exit'));
      expect(room.closed, isTrue);
      expect(room.disposed, isTrue);
    },
    skip: !liveEnabled,
  );
  testWidgets(
    'guest enters Arabic PIN and sees no result before the host agrees',
    (t) async {
      final room = await mount(t);
      await press(t, key('live-join'));
      await t.enterText(key('live-input'), '٠١٣ ٥٨٢');
      await press(t, key('live-consent'));
      await press(t, key('live-submit'));
      expect(key('live-choice-other'), findsNothing);
      await press(t, key('live-choice-change'));
      await press(t, key('live-submit'));
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(key('after-round-toggle'), findsNothing);
      expect(find.text('التخمين وصل'), findsOneWidget);
      room.shared = true;
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(key('after-round-toggle'), findsOneWidget);
      await press(t, key('live-done'));
      expect(room.closed, isTrue);
    },
    skip: !liveEnabled,
  );
  testWidgets('hidden page drops pairing and clears invitation', (t) async {
    final room = await mount(t, host: true);
    await press(t, key('challenge-2026-12-17'));
    await press(t, key('live-host'));
    await press(t, key('live-consent'));
    await press(t, key('live-submit'));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
      await t.pump();
    }
    expect(room.closed, isTrue);
    expect(find.text('013 582'), findsNothing);
    expect(find.text('انتهت الجولة'), findsOneWidget);
    await press(t, key('live-done'));
  }, skip: !liveEnabled);
}
