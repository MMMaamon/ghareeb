import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/cloud/participation.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/conversations/repository.dart';
import 'package:ghareeb/conversations/state.dart' show inboxProvider;
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/discovery/consent.dart';
import 'package:ghareeb/styles/ghareeb_theme.dart';
import 'package:ghareeb/translation/phrases.dart';

import 'widget_helpers.dart';

Json _profile(String id) => {
  'id': id,
  'name': id == 'me' ? 'بومة السهر' : 'ثعلب فضولي',
  'avatar': 1,
  'created_at': '2026-12-01',
  'points': 0,
};

class _Board implements CommunityRepository {
  @override
  bool demo = false;
  bool pilot = true;
  bool discovery = true;
  bool blocked = false;

  @override
  Future<Json> load() async => decodeBoard({
    'day_id': '2026-12-19',
    'me': _profile('me'),
    'members': [_profile('peer')],
    'blocked': [if (blocked) _profile('peer')],
    'pilot': pilot,
    'discoverable': discovery,
    'suggestions': [
      {
        'member_id': 'peer',
        'agreed_day': '2026-12-17',
        'also_day': '2026-12-18',
        'shared_option': 'ask',
      },
    ],
  });

  @override
  Future<void> mutate(String name, Json params) async {
    if (name != 'gh_block' || params['p_member'] != 'peer') {
      throw StateError(name);
    }
    blocked = params['p_blocked'] as bool;
  }
}

class _Chats implements ConversationRepository {
  bool outgoing = false, enabled = true, fail = false;
  String? status;
  final actions = <String>[];
  final messages = <String>[];
  final reports = <String, String>{};
  int reads = 0;

  @override
  Future<Inbox> inbox() async {
    reads++;
    if (fail) throw const CommunityError('gh_store');
    return Inbox.fromJson({
      'enabled': enabled,
      'invitations': [
        if (status == 'pending' || status == 'accepted')
          {
            'id': 'one',
            'status': status,
            'outgoing': outgoing,
            'peer': _profile('peer'),
          },
      ],
      'unavailable': [if (status == 'done') 'peer'],
    });
  }

  @override
  Future<void> invite(String memberId) async {
    actions.add('invite $memberId');
    outgoing = true;
    status = 'pending';
  }

  @override
  Future<void> respond(String invitationId, String action) async {
    actions.add('$action $invitationId');
    status = action == 'accept' ? 'accepted' : 'done';
  }

  @override
  Future<List<ChatMessage>> thread(String invitationId) async => [
    ChatMessage.fromJson({
      'id': 'received',
      'body': 'أهلاً',
      'mine': false,
      'created_at': '2026-12-19',
    }),
    for (final text in messages)
      ChatMessage.fromJson({
        'id': 'mine',
        'body': text,
        'mine': true,
        'created_at': '2026-12-20',
      }),
  ];

  @override
  Future<void> send(String invitationId, String body) async {
    if (body.contains('@')) throw const CommunityError('gh_contact');
    messages.add(body);
  }

  @override
  Future<void> reportMessage(String messageId, String reason) async {
    reports[messageId] = reason;
  }
}

void main() {
  setUpAll(() async {
    await loadFonts();
    await PhraseBook.load();
  });

  Future<void> show(WidgetTester t, _Board board, _Chats? chat) async {
    t.view.physicalSize = const Size(320, 820);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(board),
          conversationsProvider.overrideWithValue(chat),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ghareebTheme(false),
          home: const Scaffold(
            body: SingleChildScrollView(child: DiscoveryPanel()),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  for (final config in ['demo', 'disabled', 'no client']) {
    testWidgets('no chat access for $config', (t) async {
      final board = _Board()
        ..demo = config == 'demo'
        ..pilot = config != 'disabled';
      final chat = _Chats();
      await show(t, board, config == 'no client' ? null : chat);
      expect(key('open-inbox'), findsNothing);
      expect(chat.reads, 0);
    });
  }

  testWidgets('only a text-free invitation, no resend after withdrawal', (
    t,
  ) async {
    final chat = _Chats();
    await show(t, _Board(), chat);
    await press(t, key('open-inbox'));
    await press(t, key('invite-peer'));
    expect(find.byType(TextField), findsNothing);
    await press(t, key('chat-confirm'));
    expect(chat.actions, ['invite peer']);
    expect(key('chat-open-one'), findsNothing);
    expect(key('chat-input'), findsNothing);
    await press(t, find.text('سحب الدعوة'));
    expect(chat.actions, ['invite peer', 'cancel one']);
    expect(key('invite-peer'), findsNothing);
  });

  testWidgets('loading failure retries, decline without disclosing a reason', (
    t,
  ) async {
    final chat = _Chats()
      ..status = 'pending'
      ..fail = true;
    await show(t, _Board(), chat);
    await press(t, key('open-inbox'));
    expect(key('invite-peer'), findsNothing);
    chat.fail = false;
    await press(t, find.text('إعادة المحاولة'));
    await press(t, find.text('رفض'));
    expect(chat.actions, ['decline one']);
    expect(key('invite-peer'), findsNothing);
  });

  testWidgets(
    'a conversation requires acceptance, survives discovery withdrawal, and can end',
    (t) async {
      final chat = _Chats()..status = 'pending';
      await show(t, _Board()..discovery = false, chat);
      await press(t, key('open-inbox'));
      expect(key('chat-open-one'), findsNothing);
      await press(t, find.text('قبول الدعوة'));
      expect(chat.actions, ['accept one']);
      await press(t, key('chat-open-one'));
      await t.enterText(key('chat-input'), 'x@y.z');
      await t.pumpAndSettle();
      await press(t, key('chat-send'));
      expect(chat.messages, isEmpty);
      expect(find.textContaining('احذف أرقام التواصل'), findsOneWidget);
      await t.enterText(key('chat-input'), 'يا أهلاً');
      await t.pumpAndSettle();
      await press(t, key('chat-send'));
      expect(chat.messages, ['يا أهلاً']);
      expect(key('report-chat-mine'), findsNothing);
      await press(t, key('report-chat-received'));
      await press(t, find.text('إساءة أو تنمّر'));
      await press(t, key('chat-confirm'));
      expect(chat.reports, {'received': 'إساءة أو تنمّر'});
      await press(t, find.byTooltip('خيارات المحادثة'));
      await press(t, find.text('إغلاق المحادثة'));
      await press(t, key('chat-confirm'));
      expect(chat.actions.last, 'close one');
      expect(key('chat-input'), findsNothing);
      expect(key('chat-open-one'), findsNothing);
    },
  );

  testWidgets(
    'Ending a private conversation removes the translated transcript',
    (t) async {
      final chat = _Chats()..status = 'accepted';
      chat.messages.add('مرحبا');
      await show(t, _Board(), chat);
      await press(t, key('open-inbox'));
      await press(t, key('chat-open-one'));
      final input = key('chat-input');
      final scope = ProviderScope.containerOf(t.element(input), listen: false);
      await t.enterText(input, 'مرحبا');
      await t.pumpAndSettle();
      await press(t, key('translate-draft-chat'));
      await press(t, key('translation-apply'));
      expect(t.widget<TextField>(input).controller!.text, 'Hello');
      expect(chat.messages, ['مرحبا']);
      await press(t, key('translation-undo-chat'));
      expect(t.widget<TextField>(input).controller!.text, 'مرحبا');
      await press(t, key('translate-chat-received'));
      final result = key('translation-text');
      expect(t.widget<SelectableText>(result).data, 'Hi');
      expect(key('translate-external'), findsNothing);
      await press(t, key('translation-next'));
      expect(t.widget<SelectableText>(result).data, 'Hello');
      chat.status = 'done';
      scope.invalidate(inboxProvider);
      await t.pumpAndSettle();
      expect(result, findsNothing);
      expect(input, findsNothing);
      expect(key('translation-next'), findsNothing);
      expect(chat.messages, ['مرحبا']);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('a stale peer is hidden and cannot be messaged after blocking', (
    t,
  ) async {
    final chat = _Chats()..status = 'accepted';
    final board = _Board();
    await show(t, board, chat);
    await press(t, key('open-inbox'));
    await press(t, key('chat-open-one'));
    await t.enterText(key('chat-input'), 'مسوّدة');
    await press(t, find.byTooltip('خيارات المحادثة'));
    await press(t, find.text('حظر الشخصية'));
    await press(t, key('chat-confirm'));
    expect(board.blocked, isTrue);
    expect(key('chat-open-one'), findsNothing);
    expect(key('chat-input'), findsNothing);
    expect(chat.messages, isEmpty);
  });

  for (final cause in ['closed', 'disabled']) {
    testWidgets('recheck before sending after being $cause while typing', (
      t,
    ) async {
      final chat = _Chats()..status = 'accepted';
      await show(t, _Board(), chat);
      await press(t, key('open-inbox'));
      await press(t, key('chat-open-one'));
      await t.enterText(key('chat-input'), 'مسوّدة');
      await t.pumpAndSettle();
      if (cause == 'closed') {
        chat.status = 'done';
      } else {
        chat.enabled = false;
      }
      await press(t, key('chat-send'));
      expect(chat.messages, isEmpty);
      expect(key('chat-input'), findsNothing);
      expect(find.text('أهلاً'), findsNothing);
    });
  }
}
