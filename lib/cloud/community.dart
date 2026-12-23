import 'package:supabase_flutter/supabase_flutter.dart';
import '../appeals/repository.dart';
import '../data/repository.dart';
import 'participation.dart';
import '../conversations/repository.dart';
import '../scenarios/catalog.dart' show scenarios;
import '../scenarios/scenario.dart' show Scenario, ScenarioDay;

part 'challenges.dart';

class RemoteCommunity implements CommunityRepository {
  const RemoteCommunity(this.client, {this.session});
  final SupabaseClient client;
  final ({String account, String? Function() current})? session;

  // An open editor, old thread, or delayed response may outlive the account
  // that started it. Never use another account's active session on its behalf.
  void _checkAccount() {
    final owner = session;
    if (owner != null && owner.current() != owner.account) {
      throw const CommunityError('gh_phone');
    }
  }

  @override
  bool get demo => false;

  Future<Object?> _rpc(String name, Json params) async {
    _checkAccount();
    try {
      final result = await client
          .rpc<Object?>(name, params: params)
          .timeout(const Duration(seconds: 20));
      _checkAccount();
      return result;
    } on PostgrestException catch (error) {
      _checkAccount();
      // Never send raw server errors or identifiers to UI.
      throw CommunityError(switch (error.code) {
        '23505' => 'gh_duplicate',
        'PGRST202' || '42883' => 'gh_unavailable',
        _ => error.message,
      });
    }
  }

  @override
  Future<Json> load() async =>
      decodeBoard((await _rpc('gh_board', {}))! as Json);
  @override
  Future<void> mutate(String name, Json params) async {
    await _rpc(name, params);
  }
}

/// Installed only for the isolated local debug client. Enabling the SQL pilot
/// is a separate decision. The server authorizes every read and every action.
final class PilotConversations implements ConversationRepository {
  const PilotConversations(this._remote);
  final RemoteCommunity _remote;

  @override
  Future<Inbox> inbox() async =>
      Inbox.fromJson((await _remote._rpc('gh_inbox', {}))! as Json);

  @override
  Future<void> invite(String memberId) =>
      _remote.mutate('gh_invite', {'p_member': memberId});

  @override
  Future<void> respond(String invitationId, String action) => _remote.mutate(
    'gh_respond',
    {'p_invitation': invitationId, 'p_action': action},
  );

  @override
  Future<List<ChatMessage>> thread(String invitationId) async {
    final rows = await _remote._rpc('gh_thread', {
      'p_invitation': invitationId,
    });
    return (rows as List<dynamic>)
        .cast<Json>()
        .map(ChatMessage.fromJson)
        .toList(growable: false);
  }

  @override
  Future<void> send(String invitationId, String body) => _remote.mutate(
    'gh_send',
    {'p_invitation': invitationId, 'p_body': body.trim()},
  );

  @override
  Future<void> reportMessage(String messageId, String reason) => _remote.mutate(
    'gh_report_message',
    {'p_message': messageId, 'p_reason': reason.trim()},
  );
}

/// A stale route must neither act as a newly authenticated account nor
/// display the prior account's late response. The server enforces role checks.
final class PilotAppeals implements AppealsRepository {
  const PilotAppeals(this._remote, this._account, this._currentAccount);

  final RemoteCommunity _remote;
  final String _account;
  final String? Function() _currentAccount;

  Future<Object?> _call(String name, Json params) async {
    if (_currentAccount() != _account) throw const CommunityError('gh_phone');
    final result = await _remote._rpc(name, params);
    if (_currentAccount() != _account) throw const CommunityError('gh_phone');
    return result;
  }

  @override
  Future<List<AppealCase>> mine() async =>
      ((await _call('gh_my_cases', {})) as List<dynamic>)
          .cast<Json>()
          .map(AppealCase.mine)
          .toList(growable: false);

  @override
  Future<List<AppealCase>> queue() async =>
      ((await _call('gh_appeal_queue', {})) as List<dynamic>)
          .cast<Json>()
          .map((row) => AppealCase.review(presentModerationContent(row)))
          .toList(growable: false);

  @override
  Future<void> submit(String id, String reason) async {
    if (!validAppealReason(reason)) throw const CommunityError('gh_invalid');
    await _call('gh_appeal', {'p_case': id, 'p_reason': reason.trim()});
  }

  @override
  Future<void> decide(String id, AppealDecision decision) async {
    await _call('gh_decide_appeal', {
      'p_case': id,
      'p_decision': decision.name,
    });
  }
}
