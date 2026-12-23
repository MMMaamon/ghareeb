import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghareeb/cloud/community.dart';
import 'package:ghareeb/data/models.dart';
import 'package:ghareeb/data/repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'demo_test.dart' show fails;

// Exercise the actual PostgREST client with a memory-only transport. No login,
// credentials, OTP or locally saved board are involved.
void main() {
  test(
    'A retired session cannot read late replies or publish as the next user',
    () async {
      String? account = 'owner';
      var calls = 0;
      final client = SupabaseClient(
        'http://127.0.0.1:56321',
        'sb_publishable_fixture',
        accessToken: () async => 'fixture',
        httpClient: MockClient((request) async {
          calls++;
          account = 'next';
          return http.Response(
            '[]',
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      final remote = RemoteCommunity(
        client,
        session: (account: 'owner', current: () => account),
      );
      final messages = PilotConversations(remote);
      await expectLater(messages.thread('old'), fails('gh_phone'));
      await expectLater(messages.send('old', 'نص'), fails('gh_phone'));
      await expectLater(messages.invite('member'), fails('gh_phone'));
      await expectLater(remote.load(), fails('gh_phone'));
      account = null;
      await expectLater(remote.mutate('gh_publish', {}), fails('gh_phone'));
      expect(calls, 1);
    },
  );
  test('API 3 RPC payloads round-trip across the Flutter adapter', () async {
    final calls = <(String, Json)>[];
    const peer = {
      'id': 'peer',
      'name': 'قط هادئ',
      'avatar': 2,
      'points': 0,
      'created_at': '2026-12-17',
    };
    final client = SupabaseClient(
      'http://127.0.0.1:56321',
      'sb_publishable_fixture',
      accessToken: () async => 'fixture',
      httpClient: MockClient((request) async {
        expect(request.method, 'POST');
        final name = request.url.pathSegments.last;
        expect(request.url.path, '/rest/v1/rpc/$name');
        final args = jsonDecode(utf8.decode(request.bodyBytes)) as Json;
        calls.add((name, args));
        final Object? response = switch (name) {
          'gh_board' => {
            'day_id': '2026-12-17',
            'fortnight_since': '2026-12-24',
            'me': {...peer, 'id': 'owner'},
            'pilot': true,
          },
          'gh_inbox' => {
            'enabled': true,
            'invitations': [
              {
                'id': 'i',
                'peer': peer,
                'outgoing': false,
                'status': 'accepted',
              },
            ],
          },
          'gh_thread' => [
            {
              'id': 'msg',
              'mine': false,
              'created_at': '2026-12-17',
              'body': 'أهلًا',
            },
          ],
          'gh_send' when args['p_body'] == 'متوقف' => {
            'code': 'P0001',
            'message': 'gh_chat_off',
          },
          _ => null,
        };
        if (response == null) return http.Response('', 204, request: request);
        return http.Response.bytes(
          utf8.encode(jsonEncode(response)),
          response is Json && response['code'] != null ? 400 : 200,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(client.dispose);
    final db = RemoteCommunity(client);
    final chats = PilotConversations(db);
    final board = Community.fromJson(await db.load());
    expect(board.pilot, isTrue);
    expect(board.scenario!.others, isEmpty);
    await db.mutate('gh_set_impact', {'p_target': 'post:p', 'p_kind': null});
    expect((await chats.inbox()).active('i')!.peer.name, 'قط هادئ');
    await chats.invite('peer');
    await chats.respond('i', 'accept');
    expect((await chats.thread('i')).single.body, 'أهلًا');
    await chats.send('i', ' مرحبًا ');
    await chats.reportMessage('msg', ' إزعاج ');
    await expectLater(chats.send('i', 'متوقف'), fails('gh_chat_off'));
    expect(calls.map((e) => e.$1), [
      'gh_board',
      'gh_set_impact',
      'gh_inbox',
      'gh_invite',
      'gh_respond',
      'gh_thread',
      'gh_send',
      'gh_report_message',
      'gh_send',
    ]);
    expect(calls[1].$2, {'p_target': 'post:p', 'p_kind': null});
    expect(calls[3].$2, {'p_member': 'peer'});
    expect(calls[4].$2, {'p_invitation': 'i', 'p_action': 'accept'});
    expect(calls[5].$2, {'p_invitation': 'i'});
    expect(calls[6].$2, {'p_invitation': 'i', 'p_body': 'مرحبًا'});
    expect(calls[7].$2, {'p_message': 'msg', 'p_reason': 'إزعاج'});
  });
}
