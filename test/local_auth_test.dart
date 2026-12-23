import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:ghareeb/live/network.dart';
import 'package:ghareeb/local/world.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'review_helpers.dart' show loadReviewFonts;
import 'widget_helpers.dart' show key;

const _username = 'trial_member';
const _password = 'first example pass';
const _changed = 'second example pass';
final _initial = List.filled(8, 'abc12').join('-');
final _rotated = List.filled(8, 'baa23').join('-');
final _reset = List.filled(8, 'ccd34').join('-');

// Only the vault primitive is replaced. The same controller, transport,
// credential checks, recovery flow and local repository serve the UI.
class _Vault {
  final calls = <String>[];

  String token(Object? value) => value == _password
      ? '1' * 64
      : value == _changed
      ? '2' * 64
      : '0' * 64;
  String proof(Object? value) {
    if (value == _initial.replaceAll('-', '')) return '3' * 64;
    if (value == _rotated.replaceAll('-', '')) return '4' * 64;
    if (value == _reset.replaceAll('-', '')) return '5' * 64;
    return '6' * 64;
  }

  Future<Json> call(Json input) async {
    final op = input['op'] as String;
    calls.add(op);
    final pass = token(input['password']);
    final old = input['vault'] as Json?;
    if (op == 'credential') return {'password': pass};
    if (op == 'recoverProof') return {'proof': proof(input['code'])};
    if (op == 'unlock') {
      if (old?['wrapped'] != 'wrapped-$pass') {
        throw const CommunityError('gh_login');
      }
      return {'local': 'test-local-private-part'};
    }
    if (!const {'create', 'recover', 'rotate'}.contains(op)) {
      throw const CommunityError('gh_vault');
    }
    if (op == 'recover' && old?['proof'] != proof(input['code'])) {
      throw const CommunityError('gh_recovery');
    }
    final code = op == 'recover'
        ? _reset
        : op == 'rotate'
        ? _rotated
        : _initial;
    return {
      'password': pass,
      'vault': <String, dynamic>{
        'pub': old?['pub'] ?? 'example-public-part',
        'wrapped': 'wrapped-$pass',
        'backup': 'recovery-envelope',
        'proof': proof(code.replaceAll('-', '')),
      },
      'local': 'test-local-private-part',
      'code': code,
    };
  }
}

class _Session {
  _Session(this.t);
  final WidgetTester t;
  final world = LocalWorld.seeded();
  final vault = _Vault();

  Future<void> start({Size size = const Size(900, 1650)}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'auth-sentinel': 'device-only'});
    await t.pumpWidget(
      LocalPlayground(temporary: true, world: world, vault: vault.call),
    );
    await t.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 10),
    );
    expect(world.viewer, world.examples.first);
    await auth();
  }

  Future<void> auth() async {
    await press('local-picker');
    await press('local-auth');
    expect(key('live-signin'), findsOneWidget);
    expect(world.viewer, isEmpty);
    expect(world.account, isNull);
  }

  Future<void> press(String id) async {
    final target = key(id);
    if (target.evaluate().isEmpty) {
      final list = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .last;
      await t.scrollUntilVisible(target, 260, scrollable: list);
      await t.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 10),
      );
    }
    if (target.hitTestable().evaluate().isEmpty) {
      await Scrollable.ensureVisible(t.element(target), alignment: .5);
      await t.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 10),
      );
    }
    expect(target.hitTestable(), findsOneWidget, reason: id);
    await t.tap(target);
    await t.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 10),
    );
  }

  Future<void> enter(String id, String value) async {
    final field = key('live-$id');
    await t.ensureVisible(field);
    await t.enterText(field, value);
    await t.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 10),
    );
  }

  Future<void> saveCode(String expected) async {
    expect(key('live-backup-value'), findsNothing);
    expect(t.widget<FilledButton>(key('live-code-done')).onPressed, isNull);
    await press('live-reveal-code');
    // Whole groups on each line; the copied value keeps its own form.
    final shown = t.widget<SelectableText>(key('live-backup-value')).data!;
    expect(shown.replaceAll('\n', '-'), expected);
    await press('live-code-saved');
    await press('live-code-done');
    expect(key('live-backup-value'), findsNothing);
  }

  Future<String> register() async {
    await press('live-toggle-register');
    await enter('username', _username);
    await enter('password', _password);
    await enter('repeat', _password);
    await press('live-register');
    expect(world.account, _username);
    expect(world.viewer, isEmpty);
    expect(t.widget<InkWell>(key('local-picker')).onTap, isNull);
    await saveCode(_initial);
    expect(t.widget<FilledButton>(key('live-join')).onPressed, isNull);
    await press('live-avatar-7');
    await press('live-adult');
    await press('live-join');
    final person = world.viewer;
    expect(person, isNotEmpty);
    expect(world.examples, isNot(contains(person)));
    expect(world.members[person]?['avatar'], 7);
    expect(world.publicKeys[person], 'example-public-part');
    expect(key('live-tab-4'), findsOneWidget);
    return person;
  }

  Future<void> logout() async {
    await press('live-tab-4');
    await press('live-logout');
    expect(world.viewer, isEmpty);
    expect(world.account, isNull);
    expect(key('live-signin'), findsOneWidget);
    expect(key('live-tab-4'), findsNothing);
  }

  Future<void> login(String pass) async {
    await enter('username', _username);
    await enter('password', pass);
    await press('live-signin');
  }

  Future<void> recover(String code) async {
    if (key('live-recovery-input').evaluate().isEmpty) {
      await press('live-forgot');
    }
    await enter('username', _username);
    await enter('recovery-input', code);
    await enter('password', _changed);
    await enter('repeat', _changed);
    await press('live-reset');
  }

  Future<void> finish() async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 10),
    );
    final data = world.encode();
    for (final value in [
      _password,
      _changed,
      'test-local-private-part',
      _initial,
      _reset,
      _rotated,
    ]) {
      expect(data, isNot(contains(value)));
    }
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {'auth-sentinel'});
    expect(prefs.getString('auth-sentinel'), 'device-only');
    expect(t.takeException(), isNull);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadReviewFonts);

  testWidgets(
    'Temporary registration, logout and sign-in preserve just one local profile on mobile',
    (t) async {
      final s = _Session(t);
      await s.start(size: const Size(390, 844));
      final person = await s.register();
      final serialized = s.world.encode();
      final restarted = LocalWorld.decode(serialized);
      expect(restarted.viewer, isEmpty);
      expect(restarted.account, isNull);
      expect(restarted.members, contains(person));
      expect(jsonEncode(s.world.feed()), isNot(contains(_username)));
      await s.logout();
      await s.login('wrong passphrase');
      expect(key('live-login-error'), findsOneWidget);
      expect(s.world.viewer, isEmpty);
      await s.login(_password);
      expect(s.world.viewer, person);
      expect(s.world.members, hasLength(5));
      expect(
        s.vault.calls,
        containsAllInOrder(['create', 'credential', 'credential', 'unlock']),
      );
      await s.finish();
    },
  );

  testWidgets(
    'Switching to an example removes the named session and its private state',
    (t) async {
      final s = _Session(t);
      await s.start();
      final person = await s.register();
      final target =
          s.world.posts.values.firstWhere((p) => p['parent_id'] == null)['id']
              as String;
      s.world.mutate({
        'op': 'save',
        'post': target,
        'viewer': person,
        'enabled': true,
      });
      expect(s.world.feed()['saved'], contains(target));
      final peer = s.world.examples.last;
      await s.press('local-picker');
      expect(key('local-person-$person'), findsNothing);
      expect(find.text(_username), findsNothing);
      await s.press('local-person-$peer');
      expect(s.world.account, isNull);
      expect(s.world.viewer, peer);
      expect(s.world.feed()['saved'], isNot(contains(target)));
      expect(jsonEncode(s.world.feed()), isNot(contains(_username)));
      await s.press('live-tab-4');
      expect(key('live-logout'), findsOneWidget);
      expect(key('live-recovery-settings'), findsNothing);
      await s.auth();
      expect(
        t.widget<TextField>(key('live-password')).controller!.text,
        isEmpty,
      );
      await s.login(_password);
      expect(s.world.viewer, person);
      expect(s.world.feed()['saved'], contains(target));
      await s.finish();
    },
  );

  testWidgets(
    'Recovery rotates codes and credentials without losing the member or posting identity',
    (t) async {
      final s = _Session(t);
      await s.start();
      final person = await s.register();
      final post = s.world.uuid();
      s.world.mutate({
        'op': 'publish',
        'id': post,
        'viewer': person,
        'topic': 'life',
        'kind': 'story',
        'body': 'استنيت صاحبي يكمل كلامه قبل ما أتكلم.',
      });
      await s.logout();
      await s.recover('fa' * 20);
      expect(key('live-login-error'), findsOneWidget);
      expect(s.vault.calls, isNot(contains('recover')));
      await s.recover(_initial);
      await s.saveCode(_reset);
      expect(s.world.viewer, isEmpty);
      expect(s.world.account, isNull);
      expect(key('live-signin'), findsOneWidget);
      await s.recover(_initial);
      expect(key('live-login-error'), findsOneWidget);
      await s.press('live-toggle-register');
      await s.login(_password);
      expect(key('live-login-error'), findsOneWidget);
      await s.login(_changed);
      expect(s.world.viewer, person);
      expect(s.world.publicKeys[person], 'example-public-part');
      expect(s.world.posts[post]?['author_id'], person);
      expect(s.vault.calls.where((op) => op == 'recover'), hasLength(1));
      await s.finish();
    },
  );

  testWidgets(
    'Rotate in settings keeps the password but invalidates the previous recovery code',
    (t) async {
      final s = _Session(t);
      await s.start();
      final person = await s.register();
      await s.press('local-picker');
      await s.press('local-classic');
      expect(key('local-picker'), findsNothing);
      expect(t.takeException(), isNull);
      expect(key('local-return'), findsOneWidget);
      await s.press('local-return');
      expect(s.world.viewer, person);
      await s.press('live-tab-4');
      await s.press('live-recovery-settings');
      await s.enter('rotate-username', _username);
      await s.enter('rotate-password', _password);
      await s.press('live-replace-code');
      await s.saveCode(_rotated);
      expect(s.world.viewer, person);
      await s.logout();
      await s.login(_password);
      expect(s.world.viewer, person);
      await s.logout();
      await s.recover(_initial);
      expect(key('live-login-error'), findsOneWidget);
      await s.recover(_rotated);
      await s.saveCode(_reset);
      await s.login(_changed);
      expect(s.world.viewer, person);
      await s.finish();
    },
  );
}
