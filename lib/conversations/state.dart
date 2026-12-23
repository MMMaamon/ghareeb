import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../l10n/catalog.dart';
import 'repository.dart';

typedef PilotSession = ({String viewer, ConversationRepository client});

final pilotSessionProvider = Provider.autoDispose<PilotSession?>((ref) {
  final board = ref.watch(communityProvider).value;
  final client = ref.watch(conversationsProvider);
  if (board == null ||
      !board.pilot ||
      board.me == null ||
      client == null ||
      ref.watch(repositoryProvider).demo) {
    return null;
  }
  return (viewer: board.me!.id, client: client);
});

final inboxProvider = FutureProvider.autoDispose<Inbox>((ref) {
  final session = ref.watch(pilotSessionProvider);
  if (session == null) throw const CommunityError('gh_chat_off');
  return session.client.inbox();
}, retry: (_, _) => null);

bool blocked(Community board, Member peer) =>
    board.me?.id == peer.id || board.blocked.any((item) => item.id == peer.id);

final messagesProvider = FutureProvider.autoDispose
    .family<List<ChatMessage>, String>((ref, id) async {
      final session = ref.watch(pilotSessionProvider);
      final board = ref.watch(communityProvider).value;
      final invitation = ref.watch(inboxProvider).asData?.value.active(id);
      if (session == null ||
          board == null ||
          invitation == null ||
          blocked(board, invitation.peer)) {
        throw const CommunityError('gh_forbidden');
      }
      final rows = (await session.client.thread(id)).toList();
      rows.sort((a, b) => b.created.compareTo(a.created));
      return rows;
    }, retry: (_, _) => null);

bool accessChanged(Object error) =>
    error is CommunityError &&
    const {
      'gh_chat_off',
      'gh_forbidden',
      'gh_missing',
      'gh_suspended',
      'gh_phone',
    }.contains(error.code);

String chatError(
  Object error, {
  bool inviting = false,
  bool reporting = false,
}) {
  if (error is! CommunityError) return errorText(error);
  return switch (error.code) {
    'gh_chat_off' => tr('المحادثات متوقفة حاليًا.'),
    'gh_limit' when inviting => tr('متاح ٣ دعوات كل ٢٤ ساعة. جرّب لاحقًا.'),
    'gh_limit' when reporting => tr('وصلت لحدّ البلاغات. جرّب لاحقًا.'),
    'gh_limit' => tr('متاح ٣٠ رسالة كل ١٠ دقايق. جرّب لاحقًا.'),
    'gh_duplicate' when !reporting => tr('فيه دعوة سابقة. مش هنكرّرها.'),
    'gh_missing' ||
    'gh_forbidden' => tr('التواصل مع الشخصية دي مش متاح حاليًا.'),
    _ => errorText(error),
  };
}
