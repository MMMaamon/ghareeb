import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart' show Json;
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart' show loadReviewFonts;
import 'widget_helpers.dart' show key;

const _member = '8f0d1b54-5a5b-4c39-9d0e-0f2a4a0b7c11';

/// The owner's own view of a community, kept in memory.
class _Site {
  _Site({this.owner = true, this.busy = false});
  final world = LocalWorld.seeded();
  final writes = <Json>[], staff = <Json>[], log = <Json>[];
  final bool owner, busy;
  Json? notice;
  bool paused = false, groupStopped = false;

  /// Everything said in the one open group, oldest first.
  late final talk = [
    for (var i = 0; i < 95; i++)
      {
        'id': 'line-$i',
        'actor': _member,
        'body': 'سطر رقم $i من الكلام',
        'at': DateTime.utc(2026, 4, 8, 16, i).toIso8601String(),
        if (i == 30) ...{'hidden': true, 'reported': true},
      },
  ];
  final asked = <Json>[];

  int _time(Json line) =>
      DateTime.parse(line['at'] as String).millisecondsSinceEpoch;

  Json help(Json q) => q['task'] == 'read'
      ? {
          'ok': true,
          'scope': 'room',
          'reason': 'abuse',
          'closed': false,
          'what': 'line',
          'room': 'كتاب أو فيلم',
          'whole': {'room': 'group-1', 'line': 'line-30'},
          'thread': [
            {
              'who': 'reported',
              'at': '2026-04-08T16:30:00Z',
              'text': 'سطر رقم 30 من الكلام',
              'hit': true,
            },
          ],
        }
      : {
          'ok': true,
          'items': [
            if (busy)
              {
                'id': 'ticket-1',
                'scope': 'room',
                'reason': 'abuse',
                'closed': false,
                'at': '2026-04-08T16:40:00Z',
              },
          ],
        };

  Json watch(Json q) {
    asked.add(q);
    expect(q['viewer'], world.viewer);
    if (q['op'] == 'remove') {
      expect(q['watch'], isTrue);
      talk.removeWhere((l) => l['id'] == q['id']);
      return {'ok': true};
    }
    expect(q['op'], 'watch');
    final spot = talk.indexWhere((l) => l['id'] == q['line']);
    var from = math.max(0, talk.length - 40), to = talk.length;
    if (q['before'] case final int time) {
      to = talk.indexWhere((l) => _time(l) >= time);
      from = math.max(0, to - 40);
    } else if (q['after'] case final int time) {
      from = talk.indexWhere((l) => _time(l) > time);
      to = math.min(talk.length, from + 40);
    } else if (spot >= 0) {
      from = math.max(0, spot - 19);
      to = math.min(talk.length, spot + 21);
    }
    return {
      'ok': true,
      'total': talk.length,
      'lines': talk.sublist(from, to),
      'faces': [
        {
          'id': _member,
          'avatar': 2,
          'name': 'ورق 100200',
          'created_at': '2026-03-01T07:00:00Z',
        },
      ],
      if (q['after'] == null) 'before': from > 0 ? _time(talk[from]) : null,
      if (q['before'] == null)
        'after': to < talk.length ? _time(talk[to - 1]) : null,
    };
  }

  int hold = 3;

  String get now => DateTime.now().toUtc().toIso8601String();

  Json view(int days) {
    final today = DateTime.now();
    Json period(int n) => {
      'members': n,
      'people': n,
      'posts': n,
      'replies': n * 2,
      'choices': n,
      'due': busy ? 4 : 0,
      'prompt': busy ? 3 : 0,
      'wait': busy ? 180 : null,
    };
    return {
      'ok': true,
      'now': now,
      'figures': {
        'days': days,
        'daily': [
          for (var i = days - 1; i >= 0; i--)
            {
              'day': DateTime(
                today.year,
                today.month,
                today.day - i,
              ).toIso8601String().substring(0, 10),
              'posts': busy ? i % 4 : 0,
              'replies': busy ? i % 3 : 0,
              'members': busy ? i % 2 : 0,
            },
        ],
        'totals': {
          'members': busy ? 40 : 1,
          'posts': busy ? 30 : 0,
          'replies': busy ? 70 : 0,
        },
        'current': period(busy ? 6 : 0),
        'previous': busy ? period(4) : null,
      },
      'waiting': {
        'count': busy ? 1 : 0,
        'items': [
          if (busy)
            {
              'id': (world.feed()['posts'] as List).cast<Json>().first['id'],
              'topic': 'work',
              'at': now,
              'text': 'أول يوم في شغل جديد ومش عارف أبدأ كلام إزاي.',
            },
        ],
      },
      'attention': {
        'reports': busy ? 2 : 0,
        'appeals': 0,
        'overdue': busy ? 1 : 0,
        'others': busy ? 1 : 0,
        'support': busy ? 1 : 0,
        'private': busy ? 1 : 0,
        if (busy) 'supportSince': now,
      },
      'site': {
        'gated': false,
        'codes': 0,
        'paused': paused,
        'hold': hold,
        'notice': ?notice,
      },
      'staff': staff,
      'groups': {
        'count': busy ? 1 : 0,
        'items': [
          if (busy)
            {
              'id': 'group-1',
              'name': 'كتاب أو فيلم',
              'people': 12,
              'lines': 40,
              if (groupStopped) 'stopped': true,
            },
        ],
      },
      if (busy) 'strangers': {'open': 4, 'met': 21},
      'start': {'posts': busy ? 9 : 1, 'members': busy ? 39 : 0},
      'log': log.reversed.toList(),
    };
  }

  Future<http.Response> handle(http.Request request) async {
    if (request.url.path == '/api/groups') {
      final q = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      return http.Response.bytes(utf8.encode(jsonEncode(watch(q))), 200);
    }
    if (request.method == 'POST') {
      final data = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      if (data['choice'] != 'owner83') {
        return http.Response.bytes(utf8.encode(jsonEncode(help(data))), 200);
      }
      expect(data['viewer'], world.viewer);
      expect(data['offset'], DateTime.now().timeZoneOffset.inMinutes);
      final action = data['action'];
      if (action != 'view') writes.add(data);
      switch (action) {
        case 'staff':
          if (data['member'] != _member) {
            return http.Response('{"error":"gh_missing"}', 404);
          }
          staff.clear();
          if (data['enabled'] == true) {
            staff.add({
              'id': _member,
              'avatar': 2,
              'name': 'ورق 100200',
              'created_at': now,
              'since': now,
            });
          }
        case 'notice':
          notice = data['text'] == null
              ? null
              : {
                  'text': data['text'],
                  'at': DateTime.now().millisecondsSinceEpoch,
                  'until': DateTime.now()
                      .add(Duration(days: data['days'] as int))
                      .toUtc()
                      .toIso8601String(),
                };
          log.add({
            'what': notice == null ? 'noticeOff' : 'noticeOn',
            'at': now,
          });
        case 'group':
          expect(data['group'], 'group-1');
          groupStopped = data['stopped'] as bool;
        case 'pause':
          paused = data['enabled'] as bool;
        case 'hold':
          hold = data['count'] as int;
      }
      return http.Response.bytes(
        utf8.encode(
          jsonEncode(view((data['days'] ?? data['days83'] ?? 7) as int)),
        ),
        200,
      );
    }
    final feed = world.feed();
    feed['extended72'] = true;
    feed['safety67'] = {
      'admin': owner,
      'operator75': owner,
      'cases': <Json>[],
      'queue': <Json>[],
    };
    feed['site83'] = {
      'paused': paused,
      if (notice case final n?) 'notice': {'text': n['text'], 'at': n['at']},
    };
    return http.Response.bytes(utf8.encode(jsonEncode(feed)), 200);
  }
}

Future<void> _start(
  WidgetTester t,
  _Site site,
  Size size, {
  double text = 1,
}) async {
  t.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final client = MockClient(site.handle);
  addTearDown(client.close);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(prefs),
        liveHttpProvider.overrideWithValue(client),
      ],
      child: const LiveNetwork(),
    ),
  );
  await t.pumpAndSettle();
  expect(key('live-home'), findsOneWidget);
}

Finder get _page =>
    find.descendant(of: key('owner83'), matching: find.byType(ListView)).last;

Future<void> _show(WidgetTester t, Finder f) async {
  if (f.hitTestable().evaluate().isEmpty) {
    await t.scrollUntilVisible(
      f,
      120,
      maxScrolls: 40,
      scrollable: find
          .descendant(of: _page, matching: find.byType(Scrollable))
          .first,
    );
    await t.pumpAndSettle();
    await Scrollable.ensureVisible(t.element(f), alignment: .5);
    await t.pumpAndSettle();
  }
}

Future<void> _tap(WidgetTester t, String id) async {
  await _show(t, key(id));
  await t.tap(key(id));
  await t.pumpAndSettle();
  expect(t.takeException(), isNull, reason: id);
}

Future<void> _panel(WidgetTester t) async {
  await t.tap(key('live-tab-4'));
  await t.pumpAndSettle();
  await t.scrollUntilVisible(
    key('account-owner83'),
    120,
    scrollable: find
        .descendant(
          of: find.byKey(const PageStorageKey('live-account')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await t.pumpAndSettle();
  await t.tap(key('account-owner83'));
  await t.pumpAndSettle();
  expect(key('owner83'), findsOneWidget);
  expect(t.takeException(), isNull);
}

Future<void> _confirm(WidgetTester t, String label) async {
  await t.tap(find.widgetWithText(FilledButton, label).last);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

void main() {
  setUpAll(loadReviewFonts);

  testWidgets('Members and moderators never see a way in', (t) async {
    await _start(t, _Site(owner: false), const Size(1280, 900));
    expect(key('rail-owner83'), findsNothing);
    await t.tap(key('live-tab-4'));
    await t.pumpAndSettle();
    expect(key('account-owner83'), findsNothing);
    await _finish(t);
  });

  testWidgets('An empty community starts with three steps', (t) async {
    final site = _Site();
    await _start(t, site, const Size(390, 844));
    await _panel(t);
    expect(key('owner83-clear'), findsOneWidget);
    expect(key('owner83-start'), findsOneWidget);
    expect(find.text('1 من 3'), findsOneWidget);
    expect(find.text('0 من 5'), findsOneWidget);
    expect(key('owner83-rows'), findsNothing);
    expect(find.text('مواقف مستنية أول ردّ'), findsNothing);
    await _show(t, key('owner83-figure-prompt'));
    // Nothing is presented as a zero percent when nothing could be answered.
    expect(
      find.descendant(
        of: key('owner83-figure-prompt'),
        matching: find.text('—'),
      ),
      findsOneWidget,
    );
    expect(find.text('أول فترة نقيسها'), findsNWidgets(3));
    await _tap(t, 'owner83-step-staff');
    expect(key('owner83-appoint'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('What needs the owner comes first and leads to it', (t) async {
    final site = _Site(busy: true);
    await _start(t, site, const Size(390, 844));
    await _panel(t);
    expect(key('owner83-need-reports'), findsOneWidget);
    expect(find.text('1 مرّ عليها 24 ساعة'), findsOneWidget);
    expect(key('owner83-need-support'), findsOneWidget);
    expect(key('owner83-need-private'), findsOneWidget);
    // An established community no longer needs the first steps.
    expect(key('owner83-start'), findsNothing);
    await _show(t, key('owner83-figure-prompt'));
    expect(find.text('75٪'), findsOneWidget);
    expect(find.text('أول ردّ بييجي بعد 3 ساعات'), findsOneWidget);
    expect(find.text('أكتر بـ2 من اللي قبلها'), findsNWidgets(2));

    await _show(t, key('owner83-rows'));
    expect(key('owner83-day'), findsOneWidget);
    final last = t.widget<Text>(key('owner83-day')).data;
    await t.tap(key('owner83-day-1'));
    await t.pumpAndSettle();
    expect(t.widget<Text>(key('owner83-day')).data, isNot(last));
    await _tap(t, 'owner83-rows');
    expect(find.textContaining('مشاركات'), findsAtLeastNWidgets(7));
    await _tap(t, 'owner83-need-others');
    expect(key('owner83-link'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('A moderator is appointed from their persona link', (t) async {
    final site = _Site();
    await _start(t, site, const Size(390, 844));
    await _panel(t);
    await _tap(t, 'owner83-people');
    FilledButton button() => t.widget(key('owner83-appoint'));
    expect(button().onPressed, isNull);
    await t.enterText(key('owner83-link'), 'https://example.com/hello');
    await t.pumpAndSettle();
    expect(find.text('ده مش رابط شخصية من غريب.'), findsOneWidget);
    expect(button().onPressed, isNull);

    // A link to somebody who left says so and appoints nobody.
    await t.enterText(
      key('owner83-link'),
      'https://ghareeb.test/?person=11111111-1111-4111-8111-111111111111',
    );
    await t.pumpAndSettle();
    await _tap(t, 'owner83-appoint');
    await _confirm(t, 'تأكيد');
    expect(site.staff, isEmpty);
    expect(find.text('مفيش عضو بالرابط ده.'), findsOneWidget);

    await t.enterText(
      key('owner83-link'),
      'https://ghareeb.test/?person=$_member',
    );
    await t.pumpAndSettle();
    await _tap(t, 'owner83-appoint');
    expect(site.staff, isEmpty);
    await _confirm(t, 'تأكيد');
    expect(site.writes.last['member'], _member);
    expect(site.writes.last['enabled'], true);
    expect(key('owner83-staff-$_member'), findsOneWidget);
    expect(t.widget<TextField>(key('owner83-link')).controller!.text, isEmpty);

    await t.tap(find.text('إزالة'));
    await t.pumpAndSettle();
    await _confirm(t, 'تأكيد');
    expect(site.writes.last['enabled'], false);
    expect(key('owner83-staff-$_member'), findsNothing);
    await _finish(t);
  });

  testWidgets('The owner sees whether strangers meet, never who', (t) async {
    final site = _Site(busy: true);
    await _start(t, site, const Size(390, 844));
    await _panel(t);
    await _tap(t, 'owner83-people');
    await _show(t, key('owner89-strangers'));
    expect(
      t.widget<Text>(key('owner89-strangers')).data,
      'غريب النهارده: كروت مفتوحة 4، مقابلات 21',
    );
    await _finish(t);
  });

  testWidgets('An open group is stopped and brought back', (t) async {
    final site = _Site(busy: true);
    await _start(t, site, const Size(390, 844));
    await _panel(t);
    await _tap(t, 'owner83-people');
    await t.dragUntilVisible(find.text('وقّفها'), _page, const Offset(0, -140));
    await t.pumpAndSettle();
    expect(find.text('أعضاء 12 · رسايل 40'), findsOneWidget);
    await t.tap(find.text('وقّفها'));
    await t.pumpAndSettle();
    expect(site.groupStopped, isTrue);
    expect(find.text('متوقفة'), findsOneWidget);
    await t.tap(find.text('رجّعها'));
    await t.pumpAndSettle();
    expect(site.groupStopped, isFalse);
    await _finish(t);
  });

  for (final (size, text) in const [
    (Size(320, 640), 2.0),
    (Size(390, 844), 1.0),
    (Size(1280, 860), 1.0),
  ]) {
    testWidgets('The owner reads a whole group at ${size.width} and ${text}x', (
      t,
    ) async {
      final site = _Site(busy: true);
      await _start(t, site, size, text: text);
      if (size.width > 1000) {
        await t.tap(key('rail-owner83'));
        await t.pumpAndSettle();
      } else {
        await _panel(t);
      }
      await t.ensureVisible(key('owner83-people'));
      await _tap(t, 'owner83-people');
      await t.dragUntilVisible(
        key('panel87-group-1'),
        _page,
        const Offset(0, -140),
      );
      await t.pumpAndSettle();
      await t.tap(key('panel87-group-1'));
      await t.pumpAndSettle();
      expect(key('watch87'), findsOneWidget);
      // It opens on the latest words and has nowhere to write.
      expect(key('watch87-line-94').hitTestable(), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      while (key('watch87-older').evaluate().isNotEmpty) {
        await t.ensureVisible(key('watch87-older'));
        await t.pumpAndSettle();
        await t.tap(key('watch87-older'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
      for (var i = 0; i < 95; i++) {
        expect(key('watch87-line-$i'), findsOneWidget, reason: '$i');
      }
      expect(site.asked.map((q) => q['op']).toSet(), {'watch'});
      await _finish(t);
    });
  }

  testWidgets('A report opens the whole talk around the reported words', (
    t,
  ) async {
    final site = _Site(busy: true);
    await _start(t, site, const Size(390, 844));
    await _panel(t);
    await _tap(t, 'owner83-review');
    await t.tap(find.text('بلاغات الرسايل والمجموعات'));
    await t.pumpAndSettle();
    await t.tap(key('help75-item-ticket-1'));
    await t.pumpAndSettle();
    await t.ensureVisible(key('help87-whole'));
    await t.pumpAndSettle();
    await t.tap(key('help87-whole'));
    await t.pumpAndSettle();
    expect(site.asked.single['line'], 'line-30');
    expect(key('watch87-line-30').hitTestable(), findsOneWidget);
    expect(find.text('الرسالة المُبلّغ عنها'), findsOneWidget);
    expect(find.text('مخفية لحد القرار'), findsOneWidget);
    // Newer words join below without moving what is being read.
    await t.ensureVisible(key('watch87-newer'));
    await t.pumpAndSettle();
    final spot = t.getTopLeft(key('watch87-line-50'));
    await t.tap(key('watch87-newer'));
    await t.pumpAndSettle();
    expect(key('watch87-line-90'), findsOneWidget);
    expect((t.getTopLeft(key('watch87-line-50')) - spot).distance, lessThan(2));
    // Removing asks first.
    await t.ensureVisible(key('watch87-remove-line-30'));
    await t.pumpAndSettle();
    await t.tap(key('watch87-remove-line-30'));
    await t.pumpAndSettle();
    expect(site.talk, hasLength(95));
    await _confirm(t, 'حذف');
    expect(site.talk, hasLength(94));
    expect(key('watch87-line-30'), findsNothing);
    await _finish(t);
  });

  testWidgets('A notice reaches home, and a member can put it away', (t) async {
    final site = _Site();
    await _start(t, site, const Size(390, 844));
    await _panel(t);
    await _tap(t, 'owner83-settings');
    await t.enterText(key('owner83-notice'), 'هنحدّث الموقع بكرة الصبح.');
    await t.pumpAndSettle();
    await _tap(t, 'owner83-notice-7');
    await _tap(t, 'owner83-notice-send');
    expect(site.writes.last['text'], 'هنحدّث الموقع بكرة الصبح.');
    expect(site.writes.last['days'], 7);
    expect(key('owner83-notice-live'), findsOneWidget);
    await _show(t, find.text('نشر إعلان'));

    await _show(t, key('owner83-pause'));
    await t.tap(key('owner83-pause'));
    await t.pumpAndSettle();
    expect(site.paused, isFalse);
    await _confirm(t, 'وقّف النشر');
    expect(site.paused, isTrue);
    await _tap(t, 'owner83-hold-5');
    expect(site.hold, 5);

    // The overview keeps saying so until writing is open again.
    await _tap(t, 'owner83-overview');
    expect(key('owner83-clear'), findsNothing);
    await _tap(t, 'owner83-need-paused');
    expect(t.widget<SwitchListTile>(key('owner83-pause')).value, isTrue);

    await t.tap(find.byType(BackButton).last);
    await t.pumpAndSettle();
    await t.tap(key('live-tab-0'));
    await t.pumpAndSettle();
    expect(key('site83-paused'), findsOneWidget);
    expect(find.text('هنحدّث الموقع بكرة الصبح.'), findsOneWidget);
    await t.tap(key('site83-close'));
    await t.pumpAndSettle();
    expect(find.text('هنحدّث الموقع بكرة الصبح.'), findsNothing);
    expect(key('site83-paused'), findsOneWidget);
    await _finish(t);
  });

  for (final (size, text) in const [
    (Size(320, 640), 1.0),
    (Size(320, 640), 2.0),
    (Size(768, 1024), 1.0),
    (Size(1280, 900), 1.0),
  ]) {
    testWidgets('Every tab fits ${size.width.round()} at ${text}x', (t) async {
      final site = _Site(busy: true)
        ..staff.add({
          'id': _member,
          'avatar': 2,
          'name': 'ورق 100200',
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'since': DateTime.now().toUtc().toIso8601String(),
        });
      await _start(t, site, size, text: text);
      if (size.width > 1000) {
        await t.tap(key('rail-owner83'));
        await t.pumpAndSettle();
      } else {
        await _panel(t);
      }
      for (final tab in ['overview', 'review', 'people', 'settings']) {
        await t.ensureVisible(key('owner83-$tab'));
        await t.tap(key('owner83-$tab'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: tab);
        for (var i = 0; i < 8; i++) {
          await t.drag(_page, const Offset(0, -500));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: '$tab $i');
        }
      }
      await _finish(t);
    });
  }
}
