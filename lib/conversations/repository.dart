import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/repository.dart';

/// Only the isolated pilot provides an implementation. Local demos never
/// manufacture invitations, incoming messages or fake acknowledgements.
final conversationsProvider = Provider<ConversationRepository?>((_) => null);

abstract interface class ConversationRepository {
  Future<Inbox> inbox();
  Future<void> invite(String memberId);
  Future<void> respond(String invitationId, String action);
  Future<List<ChatMessage>> thread(String invitationId);
  Future<void> send(String invitationId, String body);
  Future<void> reportMessage(String messageId, String reason);
}

enum InvitationStatus { pending, accepted, declined, cancelled, closed }

class Invitation {
  Invitation.fromJson(Json json)
    : id = json['id'] as String,
      status = InvitationStatus.values.byName(json['status'] as String),
      peer = Member.fromJson(json['peer'] as Json),
      outgoing = json['outgoing'] as bool;

  final String id;
  final InvitationStatus status;
  final Member peer;
  final bool outgoing;

  bool get accepted => status == InvitationStatus.accepted;
  bool get pending => status == InvitationStatus.pending;
}

class Inbox {
  Inbox.fromJson(Json json)
    : enabled = json['enabled'] == true,
      invitations = List.unmodifiable(
        (json['invitations'] as List<dynamic>? ?? const []).cast<Json>().map(
          Invitation.fromJson,
        ),
      ),
      unavailable = Set.unmodifiable(
        (json['unavailable'] as List<dynamic>? ?? const []).cast<String>(),
      );

  final bool enabled;
  final List<Invitation> invitations;
  final Set<String> unavailable;

  Invitation? active(String id) => enabled
      ? invitations
            .where((invite) => invite.id == id && invite.accepted)
            .firstOrNull
      : null;

  bool mayInvite(String id) =>
      enabled &&
      !unavailable.contains(id) &&
      !invitations.any((invite) => invite.peer.id == id);
}

class ChatMessage {
  ChatMessage.fromJson(Json json)
    : id = json['id'] as String,
      body = json['body'] as String,
      created = DateTime.parse(json['created_at'] as String),
      mine = json['mine'] as bool;

  final String id, body;
  final DateTime created;
  final bool mine;
}
