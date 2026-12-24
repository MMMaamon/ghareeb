import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/community/state.dart' show localStoreProvider;
import 'package:ghareeb/data/repository.dart' show Json;
import 'package:ghareeb/identity/avatar.dart';
import 'package:ghareeb/identity/look.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart' show loadReviewFonts;
import 'widget_helpers.dart' show key;

String _ago(Duration d) => DateTime.now().subtract(d).toUtc().toIso8601String();

/// A small site whose member can design a look, be stopped, or own the place.
class _Site {
  _Site({this.owner = false, this.stopped = false});
  final bool owner, stopped;
  final world = LocalWorld.seeded();
  final asked = <Json>[];
  Json look = const {};
  String? refuse;
  final suspended = <Json>[];
  Json health = {
    'faults': {'today': 0, 'items': <Json>[]},
    'reads': {'today': 1200, 'yesterday': 0, 'plan': 5000000, 'high': false},
    'copied': null,
  };

  Json get figures => {
    'days': 7,
    'daily': <Json>[],
    'totals': {'members': 1, 'posts': 0, 'replies': 0},
    'current': {
      'members': 0,
      'people': 0,
      'posts': 0,
      'replies': 0,
      'choices': 0,
      'due': 0,
      'prompt': 0,
      'wait': null,
    },
    'previous': null,
  };

  Json get panel => {
    'ok': true,
    'now': _ago(Duration.zero),
    'figures': figures,
    'waiting': {'count': 0, 'items': <Json>[]},
    'attention': {
      for (final name in const [
        'reports',
        'appeals',
        'overdue',
        'others',
        'support',
        'private',
      ])
        name: 0,
    },
    'site': {'gated': true, 'codes': 0, 'paused': false, 'hold': 3},
    'staff': <Json>[],
    'start': {'posts': 9, 'members': 30},
    'log': <Json>[],
    'suspended': suspended,
    'health': health,
  };

  http.Response _json(Object value, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(value)), status);

  Future<http.Response> handle(http.Request request) async {
    if (request.method == 'POST') {
      final data = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
      asked.add(data);
      if (data['op'] == 'avatar69') {
        if (refuse case final code?) return _json({'error': code}, 429);
        world.mutate({'op': 'avatar69', 'avatar': data['avatar']});
        look = {
          'until': DateTime.now()
              .add(const Duration(hours: 1))
              .toUtc()
              .toIso8601String(),
        };
        return _json({'ok': true});
      }
      if (data['choice'] == 'owner83') {
        if (data['action'] == 'lift') suspended.clear();
        return _json(panel);
      }
      if (data['choice'] == 'launch75') {
        final issued = data['action'] == 'issue';
        return _json({
          'ok': true,
          'gated': true,
          'available': issued ? data['uses'] : 0,
          if (issued) 'issued': 'abcdef0123456789abcdef01',
        });
      }
      return _json({'ok': true, 'items': <Json>[]});
    }
    final feed = world.feed();
    feed['extended72'] = true;
    feed['look86'] = look;
    feed['site83'] = {'paused': false};
    feed['safety67'] = {
      'admin': owner,
      'operator75': owner,
      'paused': stopped,
      'queue': <Json>[],
      'cases': [
        if (stopped)
          {
            'post': 'account',
            'reason': 'private',
            'reply': false,
            'status': 'hidden',
            'mine': false,
            'date': _ago(const Duration(hours: 1)),
            'until': DateTime.now()
                .add(const Duration(days: 3))
                .toUtc()
                .toIso8601String(),
          },
      ],
    };
    return _json(feed);
  }
}

Future<void> _start(
  WidgetTester t,
  _Site site, {
  Size size = const Size(390, 844),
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

Future<void> _tap(WidgetTester t, String id) async {
  final target = key(id);
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      120,
      maxScrolls: 60,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .hitTestable()
          .first,
    );
    await t.pumpAndSettle();
  }
  if (target.hitTestable().evaluate().isEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .5);
    await t.pumpAndSettle();
  }
  await t.tap(target);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull, reason: id);
}

Future<void> _finish(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  expect(t.takeException(), isNull);
}

void main() {
  setUpAll(loadReviewFonts);

  test('Every design has one number, and every number one design', () {
    for (var code = 0; code < Look.count; code++) {
      final look = Look.of(code);
      expect(look.code, code);
      // Older screens read the remainder of eight as the figure.
      expect(look.figure, code % 8);
      expect(look.shownSky, inInclusiveRange(0, Look.colors.length - 1));
    }
    expect(Look.colors.length, Look.skies - 1);
    expect(Look.skyNames.length, Look.skies - 1);
    expect(Look.sceneNames.length, Look.scenes);
    expect(Look.itemNames.length, Look.items);
    // A number from a newer version still shows its figure, with no parts.
    expect(Look.of(Look.count + 3), const Look(figure: (Look.count + 3) % 8));
  });

  test('No part of a design says man or woman', () {
    const gendered = [
      'ورد',
      'زهر',
      'فيونكة',
      'تاج',
      'طرحة',
      'حجاب',
      'رموش',
      'مكياج',
      'روج',
      'حلق',
      'عقد',
      'شنب',
      'دقن',
      'كرافت',
      'بيبيون',
      'كاب',
      'بمبي',
      'وردي',
    ];
    for (final name in [
      ...Look.skyNames,
      ...Look.sceneNames,
      ...Look.itemNames,
    ]) {
      for (final word in gendered) {
        expect(name.contains(word), isFalse, reason: '$name / $word');
      }
    }
    for (final (light, dark) in Look.colors) {
      for (final color in [light, dark]) {
        final hsl = HSLColor.fromColor(color);
        final pink = hsl.hue > 300 && hsl.hue < 350 && hsl.lightness > .55;
        expect(pink, isFalse, reason: '$color');
      }
    }
  });

  testWidgets('A member designs a look, and only the saved one is worn', (
    t,
  ) async {
    final site = _Site();
    await _start(t, site);
    await _tap(t, 'live-tab-4');
    await _tap(t, 'account-design86');
    expect(key('design86'), findsOneWidget);
    FilledButton save() => t.widget(key('design86-save'));
    expect(save().onPressed, isNull, reason: 'nothing changed yet');
    await _tap(t, 'design86-figure-3');
    await _tap(t, 'design86-sky');
    await _tap(t, 'design86-sky-9');
    await _tap(t, 'design86-scene');
    await _tap(t, 'design86-scene-2');
    await _tap(t, 'design86-item');
    await _tap(t, 'design86-item-3');
    const chosen = Look(figure: 3, sky: 10, scene: 2, item: 3);
    expect(site.asked.where((x) => x['op'] == 'avatar69'), isEmpty);
    expect(
      find.byWidgetPredicate(
        (w) => w is CharacterPose && w.index == chosen.code && w.size > 100,
      ),
      findsOneWidget,
    );
    await _tap(t, 'design86-save');
    expect(site.asked.singleWhere((x) => x['op'] == 'avatar69'), {
      ...site.asked.singleWhere((x) => x['op'] == 'avatar69'),
      'avatar': chosen.code,
    });
    expect(save().onPressed, isNull, reason: 'already saved');
    expect(
      t.widget<Text>(key('design86-note')).data,
      contains('لسه قدامك وقت تعدّل'),
    );
    // Undo goes back to what was saved, and a surprise is only a preview.
    await _tap(t, 'design86-random');
    expect(save().onPressed, isNotNull);
    await _tap(t, 'design86-reset');
    expect(save().onPressed, isNull);
    // There is nowhere to write, upload or draw.
    expect(find.byType(TextField), findsNothing);
    await _finish(t);
  });

  testWidgets('A settled look waits for its day, and says which', (t) async {
    final site = _Site()
      ..look = {
        'next': DateTime.now()
            .add(const Duration(days: 5))
            .toUtc()
            .toIso8601String(),
      };
    await _start(t, site);
    await _tap(t, 'live-tab-4');
    await _tap(t, 'account-design86');
    await _tap(t, 'design86-figure-5');
    expect(t.widget<FilledButton>(key('design86-save')).onPressed, isNull);
    expect(
      t.widget<Text>(key('design86-note')).data,
      startsWith('تقدر تغيّر شكلك تاني يوم'),
    );
    await _finish(t);
  });

  for (final (size, text) in const [
    (Size(320, 640), 1.0),
    (Size(320, 640), 2.0),
    (Size(844, 390), 1.0),
    (Size(1280, 860), 1.35),
  ]) {
    testWidgets('The designer fits $size with words at $text', (t) async {
      await _start(t, _Site(), size: size, text: text);
      await _tap(t, 'live-tab-4');
      await _tap(t, 'account-design86');
      expect(t.takeException(), isNull);
      if (key('design86-item').evaluate().isNotEmpty) {
        await _tap(t, 'design86-item');
      }
      await _tap(t, 'design86-item-${Look.items - 1}');
      await _tap(t, 'design86-save');
      await _finish(t);
    });
  }

  testWidgets('A stopped member learns why on the first page', (t) async {
    await _start(t, _Site(stopped: true));
    expect(key('paused86'), findsOneWidget);
    await _tap(t, 'paused86-why');
    expect(key('stopped86'), findsOneWidget);
    expect(find.textContaining('الإيقاف لحد'), findsOneWidget);
    expect(key('stopped86-help'), findsOneWidget);
    await _finish(t);
  });

  testWidgets('Nobody else sees that line', (t) async {
    await _start(t, _Site());
    expect(key('paused86'), findsNothing);
    await _finish(t);
  });

  group('The owner', () {
    Future<_Site> panel(WidgetTester t, _Site site) async {
      await _start(t, site, size: const Size(1280, 900));
      await _tap(t, 'rail-owner83');
      expect(key('owner83'), findsOneWidget);
      return site;
    }

    testWidgets('reads faults and usage in plain words', (t) async {
      final site = _Site(owner: true)
        ..health = {
          'faults': {
            'today': 3,
            'items': [
              {
                'place': 'community GET',
                'detail': 'D1_ERROR: Network connection lost.',
                'hits': 3,
                'at': _ago(const Duration(hours: 2)),
              },
            ],
          },
          'reads': {
            'today': 4000000,
            'yesterday': 1,
            'plan': 5000000,
            'high': true,
          },
          'copied': _ago(const Duration(days: 9)),
        };
      await panel(t, site);
      expect(find.text('أعطال في آخر 24 ساعة: 3'), findsOneWidget);
      expect(find.textContaining('Network connection lost'), findsOneWidget);
      expect(find.textContaining('آخر نسخة احتياطية'), findsOneWidget);
      await _finish(t);
    });

    testWidgets('cannot lock a copy with a short or mistyped password', (
      t,
    ) async {
      final site = await panel(t, _Site(owner: true));
      expect(find.text('لسه مفيش نسخة احتياطية عندك.'), findsOneWidget);
      await _tap(t, 'backup86-open');
      await t.enterText(key('b86-1'), 'قصيرة');
      await _tap(t, 'backup86-run');
      expect(find.text('كلمة السر من ١٢ لـ١٢٨ حرف.'), findsOneWidget);
      await t.enterText(key('b86-1'), 'كلمة سر طويلة للنسخة');
      await t.enterText(key('b86-2'), 'كلمة سر تانية للنسخة');
      await _tap(t, 'backup86-run');
      expect(find.text('الكلمتين مش زي بعض.'), findsOneWidget);
      expect(site.asked.where((x) => x['choice'] == 'backup86'), isEmpty);
      await _finish(t);
    });

    testWidgets('makes a link for a group and brings an account back', (
      t,
    ) async {
      final site = _Site(owner: true)
        ..suspended.add({
          'id': 'account:1',
          'avatar': 4,
          'name': 'ورق 100200',
          'until': DateTime.now()
              .add(const Duration(days: 3))
              .toUtc()
              .toIso8601String(),
          'at': _ago(const Duration(hours: 1)),
        });
      await panel(t, site);
      await _tap(t, 'owner83-people');
      expect(key('owner86-account:1'), findsOneWidget);
      await _tap(t, 'launch86-uses-30');
      await _tap(t, 'launch75-issue');
      expect(site.asked.lastWhere((x) => x['action'] == 'issue')['uses'], 30);
      expect(
        find.textContaining('/?invite=abcdef0123456789abcdef01'),
        findsOneWidget,
      );
      await t.tap(find.text('رجّعه دلوقتي'));
      await t.pumpAndSettle();
      expect(
        site.asked.lastWhere((x) => x['action'] == 'lift')['id'],
        'account:1',
      );
      expect(key('owner86-account:1'), findsNothing);
      await _finish(t);
    });
  });
}
