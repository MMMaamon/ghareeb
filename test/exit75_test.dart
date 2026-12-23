import 'dart:convert';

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

import 'review_helpers.dart';
import 'widget_helpers.dart' show key;

void main() {
  setUpAll(loadReviewFonts);
  testWidgets(
    'Account deletion requires confirmation and reauthentication on every attempt',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(700, 4800);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final account = LocalWorld.seeded();
      final attempts = <Json>[];
      final client = MockClient((req) async {
        if (req.url.path == '/api/account') {
          final data = jsonDecode(utf8.decode(req.bodyBytes)) as Json;
          attempts.add(data);
          if (data['op'] == 'logout') return http.Response('{"ok":true}', 200);
          if (data['password'] != '1' * 64) {
            return http.Response('{"error":"gh_login"}', 401);
          }
          return http.Response('{"ok":true,"closed":true}', 200);
        }
        final feed = account.feed();
        feed['safety67'] = {'admin': false, 'cases': <Json>[]};
        feed['extended72'] = true;
        return http.Response.bytes(utf8.encode(jsonEncode(feed)), 200);
      });
      addTearDown(client.close);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(prefs),
            liveHttpProvider.overrideWithValue(client),
            liveVaultProvider.overrideWithValue(
              (data) async => {
                'password': data['password'] == 'ordinaryStrongTest'
                    ? '1' * 64
                    : '0' * 64,
              },
            ),
          ],
          child: const LiveNetwork(),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(String id) async {
        await t.ensureVisible(key(id));
        await t.pumpAndSettle();
        await t.tap(key(id));
        await t.pumpAndSettle();
      }

      await tap('live-tab-4');
      await tap('account-safety67');
      await tap('manage75-exit');
      expect(t.widget<FilledButton>(key('exit75-submit')).onPressed, isNull);
      await tap('exit75-cancel');
      expect(attempts, isEmpty);
      await tap('manage75-exit');
      await t.enterText(key('exit75-name'), 'test_user');
      await t.enterText(key('exit75-password'), 'incorrectPassword');
      await tap('exit75-confirm');
      await tap('exit75-submit');
      expect(attempts.single['password'], '0' * 64);
      expect(
        t.widget<TextField>(key('exit75-password')).controller!.text,
        isEmpty,
      );
      expect(t.widget<FilledButton>(key('exit75-submit')).onPressed, isNull);
      await t.enterText(key('exit75-password'), 'ordinaryStrongTest');
      await tap('exit75-confirm');
      await tap('exit75-submit');
      expect(attempts[1], {
        'op': 'closeAccount',
        'confirm': true,
        'viewer': account.viewer,
        'username': 'test_user',
        'password': '1' * 64,
      });
      expect(attempts.last['op'], 'logout');
      expect(key('exit75-submit'), findsNothing);
      expect(key('live-home'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
      expect(t.takeException(), isNull);
    },
  );
}
