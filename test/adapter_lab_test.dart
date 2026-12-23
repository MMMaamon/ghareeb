@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/appeals/repository.dart';
import 'package:ghareeb/cloud/community.dart';
import 'package:ghareeb/community/state.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import 'demo_test.dart' show fails;

/// Requests are deliberately sequential. Each viewer has its own SDK,
/// Riverpod container, bearer token and authenticated PostgreSQL connection.
final class _Lab {
  _Lab(this.process)
    : replies = StreamIterator(
        process.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      ),
      diagnostics = process.stderr.transform(utf8.decoder).join();

  final Process process;
  final StreamIterator<String> replies;
  final Future<String> diagnostics;

  Future<Json> read() async {
    if (!await replies.moveNext().timeout(const Duration(seconds: 45))) {
      fail('Local PostgreSQL fixture exited: ${await diagnostics}');
    }
    return jsonDecode(replies.current) as Json;
  }

  Future<Json> request(Json command) {
    process.stdin.writeln(jsonEncode(command));
    return read();
  }

  Future<void> fixture(String command) async {
    expect(await request({'fixture': command}), {'ok': true});
  }

  // Report only the RPC and an allowlisted error shape on a failed test.
  // Never include bearer tokens, request bodies or raw server messages.
  String? _lastRpc;

  Future<http.Response> serve(http.Request req) async {
    expect(req.method, 'POST');
    final rpc = req.url.pathSegments.last;
    expect(req.url.path, '/rest/v1/rpc/$rpc');
    final response = await request({
      'authorization': req.headers['authorization'],
      'rpc': rpc,
      'body': jsonDecode(utf8.decode(req.bodyBytes)),
    });
    _lastRpc = rpc;
    final data = response['error'] ?? response['data'];
    if (data == null) return http.Response('', 204, request: req);
    if (rpc == 'gh_board' &&
        data is Json &&
        data['me'] != null &&
        data['mine'] == null) {
      // Check the actual server response before the client's own filter.
      expect(data['others'], isEmpty);
    }
    if (!response.containsKey('error')) {
      // Inspect the SQL result before the adapter can discard a leaked field.
      if (rpc == 'gh_preview_challenge') {
        expect((data as Json).keys, orderedEquals(['scenario_id']));
      } else if (rpc == 'gh_guess_challenge') {
        expect((data as Json).keys, orderedEquals(['option_id']));
      }
    }
    return http.Response.bytes(
      utf8.encode(jsonEncode(data)),
      response.containsKey('error') ? 400 : 200,
      request: req,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  Future<void> check(Future<void> Function() operation) async {
    try {
      await operation();
    } on CommunityError catch (error) {
      final code = RegExp(r'^gh_[a-z_]+$').hasMatch(error.code)
          ? error.code
          : 'unavailable';
      fail('Unexpected $code after RPC $_lastRpc');
    }
  }

  Future<void> close() async {
    await process.stdin.close();
    final code = await process.exitCode.timeout(const Duration(seconds: 40));
    await replies.cancel();
    expect(code, 0, reason: await diagnostics);
  }
}

final class _Viewer {
  _Viewer(_Lab lab, int n) {
    final token = 'lab-$n';
    final client = SupabaseClient(
      'http://127.0.0.1:56321',
      'sb_publishable_fixture',
      accessToken: () async => token,
      httpClient: MockClient(lab.serve),
    );
    addTearDown(client.dispose);
    final remote = RemoteCommunity(
      client,
      session: (account: token, current: () => token),
    );
    scope = ProviderContainer(
      overrides: [repositoryProvider.overrideWithValue(remote)],
    );
    addTearDown(scope.dispose);
    challenges = PilotChallenges(remote);
    chats = PilotConversations(remote);
    appeals = PilotAppeals(remote, token, () => token);
  }

  late final ProviderContainer scope;
  late final PilotChallenges challenges;
  late final PilotConversations chats;
  late final PilotAppeals appeals;
  CommunityController get actions => scope.read(communityProvider.notifier);
  Community get board => scope.read(communityProvider).requireValue;
  String get id => board.me!.id;

  Future<void> join(int avatar) async {
    expect((await scope.read(communityProvider.future)).me, isNull);
    await actions.join(avatar, '1995-04-16');
    expect(board.me!.avatar, avatar);
    expect(board.pilot, isFalse);
  }
}

Future<_Lab> _startLab() async {
  final lab = _Lab(
    await Process.start('python3', [
      '-B',
      'supabase/local_tests/adapter_lab.py',
    ]),
  );
  addTearDown(lab.close);
  expect(await lab.read(), {'ready': true});
  return lab;
}

void main() {
  if (Platform.environment['GHAREEB_ADAPTER_LAB'] != '1') return;
  test(
    'Flutter RPC ↔ disposable PostgreSQL | answers, consent, messages, emergency stop, appeals and block',
    () async {
      final lab = await _startLab();
      final a = _Viewer(lab, 1);
      final b = _Viewer(lab, 2);
      final mod = _Viewer(lab, 3);
      final reviewer = _Viewer(lab, 4);
      await a.join(0);
      await b.join(1);
      await mod.join(2);
      await reviewer.join(3);
      expect(a.id, isNot(b.id));
      expect((await b.chats.inbox()).enabled, isFalse);
      await lab.fixture('history');

      final day = a.board.scenario!;
      final choice = day.scenario.options.keys.first;
      await a.actions.answerScenario(day.dayId, choice, 'أفكر الأول');
      await b.actions.refresh();
      expect(b.board.scenario!.mine, isNull);
      expect(b.board.scenario!.others, isEmpty);
      await b.actions.answerScenario(day.dayId, choice, 'نفس الاختيار');
      expect(b.board.scenario!.others.single.note, 'أفكر الأول');
      await expectLater(
        a.actions.answerScenario(day.dayId, choice, 'تعديل'),
        fails('gh_answered'),
      );
      await a.actions.setDiscovery(true);
      expect(a.board.scenario!.others.single.authorId, b.id);
      expect(a.board.suggestions, isEmpty);
      await expectLater(a.chats.invite(b.id), fails('gh_forbidden'));
      await b.actions.setDiscovery(true);
      await a.actions.refresh();
      expect(a.board.suggestions.single.memberId, b.id);
      expect(b.board.suggestions.single.memberId, a.id);

      await a.chats.invite(b.id);
      final incoming = (await b.chats.inbox()).invitations.single;
      final id = incoming.id;
      expect(incoming.pending, isTrue);
      expect(incoming.outgoing, isFalse);
      expect(incoming.peer.id, a.id);
      expect((await a.chats.inbox()).invitations.single.outgoing, isTrue);
      await expectLater(a.chats.respond(id, 'accept'), fails('gh_forbidden'));
      await expectLater(a.chats.send(id, 'قبل القبول'), fails('gh_missing'));
      await b.chats.respond(id, 'accept');
      expect((await a.chats.inbox()).active(id)!.peer.id, b.id);
      const first = "رسالة 'للاختبار' فقط";
      await a.chats.send(id, ' $first ');
      await b.chats.send(id, 'رد خاص');
      final sent = await a.chats.thread(id);
      final received = await b.chats.thread(id);
      expect(sent.map((m) => m.mine), [true, false]);
      expect(received.map((m) => m.mine), [false, true]);
      expect(received.map((m) => m.body), [first, 'رد خاص']);
      expect(received.first.id, sent.first.id);
      await expectLater(mod.chats.thread(id), fails('gh_missing'));

      await lab.fixture('pause');
      for (final viewer in [a, b]) {
        await viewer.actions.refresh();
        expect(viewer.board.pilot, isFalse);
        expect(viewer.board.scenario!.others, hasLength(1));
        expect((await viewer.chats.inbox()).enabled, isFalse);
        await expectLater(viewer.chats.thread(id), fails('gh_chat_off'));
        await expectLater(viewer.chats.send(id, 'توقف'), fails('gh_chat_off'));
      }
      await expectLater(a.chats.invite(b.id), fails('gh_chat_off'));
      await b.chats.reportMessage(received.first.id, 'بلاغ اختبار');
      await expectLater(
        b.chats.reportMessage(received.first.id, 'مكرر'),
        fails('gh_duplicate'),
      );
      await mod.actions.refresh();
      final report = mod.board.reports.single;
      expect(
        report.keys,
        unorderedEquals(['id', 'body', 'reason', 'author_name', 'created_at']),
      );
      expect(report['body'], 'رسالة خاصة · $first');
      expect(report['reason'], 'بلاغ اختبار');
      await mod.actions.review(report['id'] as String, 'hide');
      final ticket = (await a.appeals.mine()).single;
      expect(ticket.target, CaseTarget.message);
      expect((await b.appeals.mine()), isEmpty);
      await a.appeals.submit(ticket.id, 'مراجعة مستقلة');
      expect(await mod.appeals.queue(), isEmpty);
      final pending = (await reviewer.appeals.queue()).single;
      expect(pending.id, ticket.id);
      expect(pending.evidence!.body, first);
      await reviewer.appeals.decide(ticket.id, AppealDecision.overturn);
      expect((await a.appeals.mine()).single.status, AppealStatus.overturned);

      await lab.fixture('resume');
      expect((await b.chats.thread(id)).first.body, first);
      await b.actions.block(a.id, true);
      expect(b.board.blocked.single.id, a.id);
      await a.actions.refresh();
      expect(a.board.suggestions, isEmpty);
      expect(a.board.scenario!.others, isEmpty);
      for (final viewer in [a, b]) {
        expect((await viewer.chats.inbox()).invitations, isEmpty);
        await expectLater(viewer.chats.thread(id), fails('gh_missing'));
        await expectLater(viewer.chats.send(id, 'محظور'), fails('gh_missing'));
      }
      await b.actions.block(a.id, false);
      expect((await a.chats.inbox()).mayInvite(b.id), isFalse);
      await expectLater(a.chats.invite(b.id), fails('gh_duplicate'));
      await expectLater(b.chats.thread(id), fails('gh_missing'));
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'G1 | two authenticated members, neutral preview, one reveal and withdrawal',
    () async {
      final lab = await _startLab();
      await lab.check(() async {
        final a = _Viewer(lab, 1);
        final b = _Viewer(lab, 2);
        await a.join(0);
        await b.join(1);
        final day = a.board.scenario!;
        final choice = day.scenario.options.keys.first;
        final different = day.scenario.options.keys.elementAt(1);
        await a.actions.answerScenario(
          day.dayId,
          choice,
          'تفصيل خاص بصاحب الدعوة',
        );
        final answered = a.board.scenario!;
        Future<String> issue() => a.challenges.create(answered, consent: true);

        await expectLater(issue(), fails('gh_chat_off'));
        // The pause/resume drill requires two active background reviewers.
        // Only the two members above exchange the test tokens.
        await _Viewer(lab, 3).join(2);
        await _Viewer(lab, 4).join(3);
        await lab.fixture('history');
        await expectLater(issue(), fails('gh_challenge_off'));
        await lab.fixture('enable_challenges');
        await expectLater(
          a.challenges.create(answered, consent: false),
          fails('gh_consent'),
        );
        // A snapshot copied into another client's request confers no rights.
        await expectLater(
          b.challenges.create(answered, consent: true),
          fails('gh_missing'),
        );
        final token = await issue();
        await expectLater(a.challenges.preview(token), fails('gh_missing'));
        final card = await b.challenges.preview(token);
        expect(card.scenarioId, day.scenario.id);
        expect(card.question, day.scenario.question);
        expect(card.options.containsKey('other'), isFalse);
        await expectLater(a.challenges.guess(card, choice), fails('gh_phone'));
        await expectLater(b.challenges.guess(card, choice), fails('gh_locked'));
        await b.actions.refresh();
        expect(b.board.scenario!.mine, isNull);
        expect(b.board.scenario!.others, isEmpty);

        await b.actions.answerScenario(
          day.dayId,
          different,
          'تفصيل خاص بالضيف',
        );
        await expectLater(
          b.challenges.guess(card, 'other'),
          fails('gh_invalid'),
        );
        // A foreign revocation is a no-op. Even a wrong guess spends the card.
        await b.challenges.revoke(token);
        final repeated = await b.challenges.preview(token);
        expect(await b.challenges.guess(card, different), choice);
        await expectLater(b.challenges.preview(token), fails('gh_missing'));
        await expectLater(
          b.challenges.guess(repeated, choice),
          fails('gh_missing'),
        );

        final second = await issue();
        expect(second, isNot(token));
        final withdrawn = await b.challenges.preview(second);
        await lab.fixture('pause');
        await expectLater(b.challenges.preview(second), fails('gh_chat_off'));
        await expectLater(
          b.challenges.guess(withdrawn, choice),
          fails('gh_chat_off'),
        );
        await a.challenges.revoke(second);
        await lab.fixture('resume');
        await expectLater(b.challenges.preview(second), fails('gh_missing'));
        await expectLater(
          b.challenges.guess(withdrawn, choice),
          fails('gh_missing'),
        );

        final third = await issue();
        final expired = await b.challenges.preview(third);
        await expectLater(issue(), fails('gh_limit'));
        await lab.fixture('expire_challenges');
        await expectLater(b.challenges.preview(third), fails('gh_missing'));
        await expectLater(
          b.challenges.guess(expired, choice),
          fails('gh_missing'),
        );

        final fourth = await issue();
        final blocked = await b.challenges.preview(fourth);
        final reverse = await b.challenges.create(
          b.board.scenario!,
          consent: true,
        );
        final correct = await a.challenges.preview(reverse);
        expect(await a.challenges.guess(correct, different), different);
        await expectLater(
          a.challenges.guess(correct, different),
          fails('gh_missing'),
        );
        await a.actions.block(b.id, true);
        await expectLater(b.challenges.preview(fourth), fails('gh_missing'));
        await expectLater(
          b.challenges.guess(blocked, choice),
          fails('gh_missing'),
        );
      });
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
