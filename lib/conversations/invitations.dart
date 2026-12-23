import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/actions.dart';
import '../community/state.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../identity/avatar.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../styles/brand.dart';
import '../widgets/common/inline_status.dart';
import 'controls.dart';
import 'repository.dart';
import 'state.dart';
import 'thread.dart';

/// The inbox remains available when discovery is turned off. Only new
/// outgoing invitations depend on the current, server-approved suggestions.
class ConversationButton extends ConsumerWidget {
  const ConversationButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(pilotSessionProvider);
    if (session == null) return const SizedBox.shrink();
    return FilledButton.tonalIcon(
      key: const ValueKey('open-inbox'),
      onPressed: () => pushPage<void>(context, (_) => _InboxPage(session)),
      icon: const Icon(Icons.forum_outlined),
      label: Text(
        context.tr('الدعوات والمحادثات'),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _InboxPage extends ConsumerStatefulWidget {
  const _InboxPage(this.session);
  final PilotSession session;

  @override
  ConsumerState<_InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends ConsumerState<_InboxPage> {
  bool _busy = false;
  String? _issue;

  void _reload() {
    ref.invalidate(inboxProvider);
    setState(() => _issue = null);
  }

  Future<void> _apply(
    Future<void> Function() action, {
    bool inviting = false,
  }) async {
    if (_busy || ref.read(pilotSessionProvider) != widget.session) return;
    setState(() {
      _busy = true;
      _issue = null;
    });
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      _issue = chatError(error, inviting: inviting);
      notice(context, _issue!);
    } finally {
      if (mounted) {
        ref.invalidate(inboxProvider);
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _invite(Member peer) async {
    final yes = await confirmConversationAction(
      context,
      tr('تدعو {0}؟', [peer.name]),
      tr('الدعوة من غير نص. هتقدروا تتكلموا لو الطرف التاني وافق.'),
      tr('إرسال الدعوة'),
    );
    if (!yes || !mounted) return;
    await _apply(() {
      final current = ref.read(communityProvider).value;
      final inbox = ref.read(inboxProvider).asData?.value;
      if (current == null ||
          !current.discoverable ||
          !current.suggestions.any((s) => s.memberId == peer.id) ||
          inbox == null ||
          !inbox.mayInvite(peer.id) ||
          blocked(current, peer)) {
        throw const CommunityError('gh_forbidden');
      }
      return widget.session.client.invite(peer.id);
    }, inviting: true);
  }

  Future<void> _respond(Invitation item, String action) => _apply(() {
    final active = ref.read(inboxProvider).asData?.value;
    if (active == null ||
        !active.enabled ||
        !active.invitations.contains(item) ||
        !item.pending ||
        (item.outgoing
            ? action != 'cancel'
            : !{'accept', 'decline'}.contains(action))) {
      throw const CommunityError('gh_forbidden');
    }
    return widget.session.client.respond(item.id, action);
  });

  Widget _tile(Member peer, String subtitle, List<Widget> buttons) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Paper(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PersonaAvatar(index: peer.avatar, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  peer.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
              ),
              IconButton(
                tooltip: tr('حظر {0}', [peer.name]),
                icon: Icon(
                  Icons.block_rounded,
                  size: 20,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                onPressed: _busy
                    ? null
                    : () => _apply(() => changeBlock(context, ref, peer)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.65,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 6, children: buttons),
        ],
      ),
    ),
  );

  Widget _existing(Invitation item) => _tile(
    item.peer,
    item.accepted
        ? tr('وافقتوا على المحادثة.')
        : item.outgoing
        ? tr('دعوتك في انتظار الرد.')
        : tr('دعوة لمحادثة نصية. تقدر ترفض من غير سبب.'),
    [
      if (item.accepted)
        FilledButton.icon(
          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
          key: ValueKey('chat-open-${item.id}'),
          onPressed: _busy
              ? null
              : () => pushPage<void>(
                  context,
                  (_) => ChatThread(widget.session, item.id),
                ),
          label: Text(tr('افتح المحادثة'), textAlign: TextAlign.center),
        )
      else if (item.outgoing)
        OutlinedButton(
          onPressed: _busy ? null : () => _respond(item, 'cancel'),
          child: Text(tr('سحب الدعوة')),
        )
      else ...[
        FilledButton.icon(
          icon: const Icon(Icons.check_rounded, size: 20),
          onPressed: _busy ? null : () => _respond(item, 'accept'),
          label: Text(tr('قبول الدعوة')),
        ),
        TextButton(
          onPressed: _busy ? null : () => _respond(item, 'decline'),
          child: Text(tr('رفض')),
        ),
      ],
    ],
  );

  Widget _body(Community board, Inbox box) {
    if (!box.enabled) {
      return const PilotStatus(error: CommunityError('gh_chat_off'));
    }
    final existing = box.invitations.where(
      (item) => (item.pending || item.accepted) && !blocked(board, item.peer),
    );
    final incoming = existing.where((item) => item.pending && !item.outgoing);
    final open = existing.where((item) => item.accepted);
    final pending = existing.where((item) => item.pending && item.outgoing);
    final eligible = [
      if (board.discoverable)
        for (final match in board.suggestions)
          if (box.mayInvite(match.memberId) &&
              board.members.containsKey(match.memberId) &&
              !blocked(board, board.members[match.memberId]!))
            (board.members[match.memberId]!, match),
    ];
    return RefreshIndicator(
      onRefresh: () async {
        if (_busy) return;
        _reload();
        // Provider state handles failures and shows the in-page retry button.
        try {
          await ref.read(inboxProvider.future);
        } catch (_) {}
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          InlineStatus(
            tr(
              'الكلام بيبدأ بعد موافقتكم أنتم الاتنين. إيقاف الظهور بيلغي الدعوات المعلّقة وبيسيب المحادثات المقبولة مفتوحة.',
            ),
            icon: Icons.verified_user_outlined,
            announce: false,
          ),
          if (_issue != null) ...[
            const SizedBox(height: 14),
            InlineStatus(_issue!, error: true),
          ],
          if (existing.isEmpty && eligible.isEmpty) ...[
            const SizedBox(height: 32),
            Icon(
              Icons.forum_outlined,
              color: Theme.of(context).colorScheme.primary,
              size: 36,
            ),
            const SizedBox(height: 12),
            Text(
              tr(
                'مفيش دعوات أو محادثات متاحة دلوقتي. الدعوات الجديدة من ترشيحات «شبهك» فقط.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.7, fontSize: 16),
            ),
          ],
          if (incoming.isNotEmpty) ...[
            _Heading(tr('دعوات وصلتك'), Icons.mark_email_unread_outlined),
            for (final invite in incoming) _existing(invite),
          ],
          if (open.isNotEmpty) ...[
            _Heading(tr('محادثاتك'), Icons.chat_bubble_outline_rounded),
            for (final invite in open) _existing(invite),
          ],
          if (pending.isNotEmpty) ...[
            _Heading(tr('في انتظار الرد'), Icons.schedule_rounded),
            for (final invite in pending) _existing(invite),
          ],
          if (eligible.isNotEmpty) ...[
            _Heading(tr('من ترشيحات «شبهك»'), Icons.people_outline_rounded),
            for (final (peer, match) in eligible)
              _tile(
                peer,
                tr('اتفقتوا في «{0}» و«{1}».', [match.title, match.alsoAgreed]),
                [
                  FilledButton.tonal(
                    key: ValueKey('invite-${peer.id}'),
                    onPressed: _busy ? null : () => _invite(peer),
                    child: Text(
                      tr('دعوة من غير رسالة'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(communityProvider).value;
    final session = ref.watch(pilotSessionProvider);
    final visible = session == widget.session && board != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('المحادثات')),
        actions: [
          if (visible)
            IconButton(
              onPressed: _busy ? null : _reload,
              tooltip: context.tr('تحديث الدعوات'),
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: !visible
                ? const PilotStatus()
                : ref
                      .watch(inboxProvider)
                      .when(
                        skipLoadingOnRefresh: false,
                        data: (box) => _body(board, box),
                        error: (e, _) => PilotStatus(error: e, retry: _reload),
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                      ),
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.label, this.icon);
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 12),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 22),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    ),
  );
}
