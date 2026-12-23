import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/mobile/config.dart';
import 'package:ghareeb/mobile/project_check.dart';
import 'package:ghareeb/mobile/session_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const instance = '7eb92d48-4b3a-427e-9583-b413530dfa95';
const second = 'b4a89b80-cbb7-4d40-b0e7-89cda834dd67';
const key = 'sb_publishable_demo';
final host = 'https://${"x" * 20}.supabase.co';
const marker = {'app': 'ghareeb', 'api': 3, 'instance_id': instance};
const ready = {
  'external': {'phone': true},
  'phone_autoconfirm': false,
};

ProjectConfig config({
  String? url,
  String id = instance,
  String apiKey = key,
  bool local = false,
  bool demo = false,
  bool enableSms = false,
}) => ProjectConfig(
  url: url ?? host,
  key: apiKey,
  instanceId: id,
  local: local,
  demo: demo,
  enableSms: enableSms,
);
Matcher problem(ProjectProblem issue) => throwsA(
  isA<ProjectCheckException>().having((e) => e.issue, 'issue', issue),
);

void main() {
  test('No credentials in the isolated demo and no implicit fallbacks', () {
    const valid = ProjectConfig(url: '', key: '', instanceId: '', demo: true);
    expect(valid.isolatedDemo, isTrue);
    expect(valid.valid(debug: true), isFalse);
    expect(config(demo: true).isolatedDemo, isFalse);
    expect(config(demo: true).valid(debug: true), isFalse);
    expect(config().valid(debug: false), isTrue);
    expect(config(id: '').valid(debug: false), isFalse);
    expect(config(apiKey: 'sb_secret_fake').valid(debug: true), isFalse);
    expect(config(apiKey: 'eyJfake').valid(debug: true), isFalse);
  });
  test('SMS opt-in cannot be mixed with the isolated demo', () {
    const mixed = ProjectConfig(
      url: '',
      key: '',
      instanceId: '',
      demo: true,
      enableSms: true,
    );
    expect(mixed.isolatedDemo, isFalse);
    expect(mixed.valid(debug: true), isFalse);
    expect(mixed.valid(debug: false), isFalse);
  });
  test(
    'Hosted login is locked before the first network call by default',
    () async {
      final client = MockClient((_) async => fail('Unexpected network'));
      for (final debug in [true, false]) {
        await expectLater(
          checkProject(config(), debug: debug, client: client, forLogin: true),
          problem(ProjectProblem.smsLocked),
        );
      }
    },
  );
  test(
    'Only opted-in hosting or debug loopback can reach login checks',
    () async {
      final local = config(url: ProjectConfig.localUrl, local: true);
      for (final (candidate, debug) in [
        (config(enableSms: true), false),
        (local, true),
      ]) {
        final paths = <String>[];
        final client = MockClient((request) async {
          expect(request.url.origin, candidate.url);
          paths.add(request.url.path);
          return http.Response(
            jsonEncode(request.method == 'POST' ? marker : ready),
            200,
          );
        });
        await checkProject(
          candidate,
          debug: debug,
          client: client,
          forLogin: true,
        );
        expect(paths, ['/rest/v1/rpc/gh_instance', '/auth/v1/settings']);
      }
      final offline = MockClient((_) async => fail('Unexpected network'));
      await expectLater(
        checkProject(local, debug: false, client: offline, forLogin: true),
        problem(ProjectProblem.configuration),
      );
    },
  );
  test('HTTP only on the isolated development port and only in debug', () {
    final local = config(url: ProjectConfig.localUrl, local: true);
    expect(local.valid(debug: true), isTrue);
    expect(local.valid(debug: false), isFalse);
    expect(config(url: ProjectConfig.localUrl).valid(debug: true), isFalse);
    expect(
      config(url: 'http://127.0.0.1:54321', local: true).valid(debug: true),
      isFalse,
    );
    for (final url in [
      '$host/',
      '$host.example.org',
      '$host:8443',
      '$host?redirect=true',
      '$host#other',
      host.replaceFirst('https:', 'http:'),
    ]) {
      expect(config(url: url).valid(debug: true), isFalse, reason: url);
    }
  });
  test('Broken configurations do not send even a preflight request', () async {
    final client = MockClient((request) async => fail('Unexpected network'));
    await expectLater(
      checkProject(config(id: 'bad'), debug: false, client: client),
      problem(ProjectProblem.configuration),
    );
  });
  test(
    'Checks only an anonymous marker and public Auth settings before login',
    () async {
      final paths = <String>[];
      final client = MockClient((request) async {
        paths.add(request.url.path);
        expect(request.url.origin, host);
        expect(request.headers['apikey'], key);
        expect(request.headers.containsKey('Authorization'), isFalse);
        expect(request.followRedirects, isFalse);
        expect(request.url.query, isEmpty);
        expect(request.body, paths.length == 1 ? '{}' : '');
        return http.Response(
          jsonEncode(paths.length == 1 ? marker : ready),
          200,
        );
      });
      await checkProject(config(), debug: false, client: client);
      expect(paths, ['/rest/v1/rpc/gh_instance', '/auth/v1/settings']);
    },
  );
  for (final (label, payload) in [
    ('wrong application', {...marker, 'app': 'other'}),
    ('different installation', {...marker, 'instance_id': second}),
    ('previous contract', {...marker, 'api': 1}),
    ('weekly calendar', {...marker, 'api': 2}),
    ('unknown contract', {...marker, 'api': 4}),
    ('absent marker', <String, Object>{}),
  ]) {
    test('Reject $label before any authentication request', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/rest/v1/rpc/gh_instance');
        return http.Response(jsonEncode(payload), 200);
      });
      await expectLater(
        checkProject(config(), debug: false, client: client),
        problem(ProjectProblem.mismatch),
      );
    });
  }
  for (final (name, value, expected) in [
    ('missing settings', <String, Object>{}, ProjectProblem.unavailable),
    (
      'unknown phone status',
      {
        'external': {'phone': 'false'},
      },
      ProjectProblem.unavailable,
    ),
    (
      'missing phone status',
      {
        'external': {'email': false},
      },
      ProjectProblem.unavailable,
    ),
    (
      'SMS disabled',
      {
        'external': {'phone': false},
      },
      ProjectProblem.smsDisabled,
    ),
    (
      'confirmation bypass',
      {...ready, 'phone_autoconfirm': true},
      ProjectProblem.autoConfirm,
    ),
    (
      'missing confirmation policy',
      {
        'external': {'phone': true},
      },
      ProjectProblem.autoConfirm,
    ),
  ]) {
    test('No phone login with $name', () async {
      final client = MockClient(
        (request) async => http.Response(
          jsonEncode(request.method == 'POST' ? marker : value),
          200,
        ),
      );
      await expectLater(
        checkProject(config(), debug: false, client: client),
        problem(expected),
      );
    });
  }
  test(
    'Reject malformed data and server errors without leaking response bodies',
    () async {
      for (final status in [200, 302, 500]) {
        final client = MockClient(
          (_) async => http.Response('invalid data', status),
        );
        await expectLater(
          checkProject(config(), debug: false, client: client),
          problem(ProjectProblem.unavailable),
        );
      }
    },
  );
  test(
    'Separate installations and users cannot reuse stored login values',
    () async {
      SharedPreferences.setMockInitialValues({'code': 'preexisting'});
      final prefs = await SharedPreferences.getInstance();
      final first = ProjectPkceStorage(prefs, config().storagePrefix);
      final other = ProjectPkceStorage(prefs, config(id: second).storagePrefix);
      await first.setItem(key: 'code', value: 'first');
      expect(await other.getItem(key: 'code'), isNull);
      await other.setItem(key: 'code', value: 'other');
      await first.removeItem(key: 'code');
      expect(await other.getItem(key: 'code'), 'other');
      expect(prefs.getString('code'), 'preexisting');
    },
  );
}
