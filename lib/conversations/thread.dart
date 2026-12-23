import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../cloud/moderation/report_dialog.dart' show messageReportReasons;
import '../community/state.dart';
import '../data/repository.dart';
import '../identity/avatar.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../styles/brand.dart';
import '../translation/local_draft_button.dart';
import '../translation/reader.dart';
import '../widgets/common/inline_status.dart';
import 'controls.dart';
import 'repository.dart';
import 'state.dart';

typedef _VisibleChat = ({String me, String peer, List<ChatMessage> messages});

class ChatThread extends ConsumerStatefulWidget {
  const ChatThread(this.session, this.invitationId, {super.key});

  final PilotSession session;
  final String invitationId;

  @override
  ConsumerState<ChatThread> createState() => _ChatThreadState();
}

class _ChatThreadState extends ConsumerState<ChatThread> {
  final _text = TextEditingController();
  late final CommunityRepository _repository;
  bool _busy = false;
  String? _issue;
  bool _revoked = false;

  @override
  void initState() {
    super.initState();
    _repository = ref.read(repositoryProvider);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _current =>
      mounted &&
      identical(ref.read(repositoryProvider), _repository) &&
      ref.read(pilotSessionProvider) == widget.session;

  Future<void> _write(
    Future<void> Function() action, {
    bool report = false,
  }) async {
    if (!_current || _busy || _revoked) return;
    setState(() {
      _busy = true;
      _issue = null;
    });
    try {
      await action();
    } catch (error) {
      if (!mounted || !_current) return;
      if (!report && accessChanged(error)) {
        _text.clear();
        _revoked = true;
        ref.invalidate(inboxProvider);
      }
      if (_revoked || report) {
        notice(context, chatError(error, reporting: report));
      } else {
        _issue = chatError(error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send(Invitation item) async {
    final body = _text.text.trim();
    if (body.isEmpty || body.runes.length > 1200) return;
    await _write(() async {
      // The other person may have closed the chat while this message was
      // being composed. The server repeats this check atomically on send.
      final fresh = await widget.session.client.inbox();
      if (!_current) return;
      final board = ref.read(communityProvider).value;
      if (board == null ||
          blocked(board, item.peer) ||
          fresh.active(item.id)?.peer.id != item.peer.id) {
        throw CommunityError(fresh.enabled ? 'gh_forbidden' : 'gh_chat_off');
      }
      await widget.session.client.send(item.id, body);
      if (!_current) return;
      _text.clear();
      ref.invalidate(messagesProvider(item.id));
    });
  }

  Future<void> _leave(Invitation item, bool block) async {
    final yes = await confirmConversationAction(
      context,
      block ? tr('حظر {0}؟', [item.peer.name]) : tr('إغلاق المحادثة؟'),
      block
          ? tr('المحادثة هتقفل ومش هترجع بعد فك الحظر. مش هتشوفوا مشاركات بعض.')
          : tr('الإغلاق نهائي للطرفين ومش محتاج تبرير.'),
      block ? tr('تأكيد الحظر') : tr('إغلاق نهائي'),
      icon: block ? Icons.block_rounded : Icons.speaker_notes_off_outlined,
      destructive: true,
    );
    if (!yes || !_current) return;
    await _write(() async {
      if (block) {
        await ref.read(communityProvider.notifier).block(item.peer.id, true);
      } else {
        await widget.session.client.respond(item.id, 'close');
      }
      if (!mounted || !_current) return;
      _revoked = true;
      _text.clear();
      ref.invalidate(inboxProvider);
      finishPage(context);
    });
  }

  Future<void> _report(ChatMessage message) async {
    if (message.mine || !_current) return;
    final reason = await showPageDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        insetPadding: const EdgeInsets.all(16),
        title: Text(
          tr('إبلاغ عن رسالة'),
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Theme.of(ctx).colorScheme.surfaceContainerLow,
            ),
            child: Text(
              message.body,
              style: TextStyle(
                color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                height: 1.6,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          for (final reason in messageReportReasons)
            SimpleDialogOption(
              onPressed: () => closePage(ctx, reason),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 34),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    ctx.tr(reason),
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ),
          TextButton(onPressed: () => closePage(ctx), child: Text(tr('رجوع'))),
        ],
      ),
    );
    if (reason == null || !mounted || !_current) return;
    final yes = await confirmConversationAction(
      context,
      tr('إرسال البلاغ؟'),
      context.tr('هيشوف المشرف الرسالة المحددة وسبب البلاغ «{0}».', [
        context.tr(reason),
      ]),
      tr('إرسال البلاغ'),
      icon: Icons.outlined_flag_rounded,
    );
    if (!yes || !_current) return;
    await _write(() async {
      await widget.session.client.reportMessage(message.id, reason);
      if (mounted && _current) notice(context, tr('اتسجّل البلاغ للمراجعة.'));
    }, report: true);
  }

  Widget _messages(
    List<ChatMessage> messages,
    List<ReaderItem> Function(WidgetRef) readItems,
  ) {
    if (messages.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(14),
          child: InlineStatus(
            tr('وافقتوا على المحادثة. حافظ على خصوصيتك ومتشاركش بيانات تواصل.'),
            icon: Icons.verified_user_outlined,
          ),
        ),
      );
    }
    return ListView.separated(
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      itemCount: messages.length,
      separatorBuilder: (_, i) =>
          SizedBox(height: messages[i].mine == messages[i + 1].mine ? 5 : 12),
      itemBuilder: (context, index) {
        final message = messages[index];
        // The list is newest first. A date belongs above the day's oldest bubble.
        final date = message.created.toLocal();
        final showDate =
            index == messages.length - 1 ||
            !DateUtils.isSameDay(date, messages[index + 1].created.toLocal());
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showDate)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  MaterialLocalizations.of(context).formatMediumDate(date),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            _Bubble(
              message: message,
              readItems: readItems,
              onReport: message.mine || _busy ? null : () => _report(message),
            ),
          ],
        );
      },
    );
  }

  void _onDraftChanged(String body) {
    final tooLong = body.runes.length > 1200;
    if (_issue != null || tooLong) {
      setState(() => _issue = tooLong ? tr('الحد الأقصى ١٢٠٠ حرف.') : null);
    }
  }

  Widget _composer(Invitation item, bool Function(WidgetRef) isCurrent) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(
                    LogicalKeyboardKey.enter,
                    control: true,
                  ): () =>
                      _send(item),
                  const SingleActivator(
                    LogicalKeyboardKey.enter,
                    meta: true,
                  ): () =>
                      _send(item),
                },
                child: TextField(
                  key: const ValueKey('chat-input'),
                  controller: _text,
                  readOnly: _busy,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: 1200,
                  onChanged: _onDraftChanged,
                  decoration: InputDecoration(
                    errorText: _issue,
                    errorMaxLines: 5,
                    hintText: tr('اكتب رسالة'),
                    counterText: '',
                  ),
                ),
              ),
            ),
            LocalDraftButton(
              id: 'chat',
              controller: _text,
              enabled: !_busy,
              maxLength: 1200,
              isCurrent: isCurrent,
              onChanged: _onDraftChanged,
            ),
            ValueListenableBuilder(
              valueListenable: _text,
              builder: (_, text, _) => IconButton.filled(
                key: const ValueKey('chat-send'),
                tooltip: tr('إرسال الرسالة'),
                style: IconButton.styleFrom(minimumSize: const Size.square(48)),
                onPressed:
                    _busy ||
                        text.text.trim().isEmpty ||
                        text.text.runes.length > 1200
                    ? null
                    : () => _send(item),
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded, size: 22),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _conversation(Invitation item, List<ChatMessage> messages) {
    final session = widget.session;

    // Recheck the exact conversation from the sheet, including while the
    // thread beneath it is obscured or waiting for fresh permission data.
    _VisibleChat? visibleChat(WidgetRef scope) {
      if (!mounted ||
          _revoked ||
          _busy ||
          widget.invitationId != item.id ||
          widget.session != session ||
          !identical(scope.watch(repositoryProvider), _repository) ||
          scope.watch(pilotSessionProvider) != session) {
        return null;
      }
      final board = scope.watch(communityProvider).asData?.value;
      final me = board?.me;
      final current = scope.watch(inboxProvider).asData?.value.active(item.id);
      if (board == null ||
          me == null ||
          current == null ||
          current.peer.id != item.peer.id ||
          blocked(board, current.peer)) {
        return null;
      }
      final rows = scope.watch(messagesProvider(item.id)).asData?.value;
      if (rows == null) return null;
      return (me: me.name, peer: current.peer.name, messages: rows);
    }

    List<ReaderItem> readItems(WidgetRef scope) {
      final chat = visibleChat(scope);
      if (chat == null) return const [];
      return [
        for (final row in chat.messages.reversed)
          ReaderItem(
            id: row.id,
            author: row.mine ? chat.me : chat.peer,
            text: row.body,
          ),
      ];
    }

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Expanded(child: _messages(messages, readItems)),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight * .74),
            child: SingleChildScrollView(
              child: _composer(item, (scope) => visibleChat(scope) != null),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(communityProvider).value;
    final active =
        !_revoked &&
        identical(ref.watch(repositoryProvider), _repository) &&
        ref.watch(pilotSessionProvider) == widget.session;
    final inbox = active ? ref.watch(inboxProvider) : null;
    final candidate = inbox?.asData?.value.active(widget.invitationId);
    final item =
        candidate != null && board != null && !blocked(board, candidate.peer)
        ? candidate
        : null;
    void refresh() => ref.invalidate(inboxProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Row(
          children: [
            if (item != null && MediaQuery.sizeOf(context).width >= 370) ...[
              PersonaAvatar(index: item.peer.avatar, size: 36),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                item?.peer.name ?? context.tr('المحادثة'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (active)
            IconButton(
              onPressed: _busy ? null : refresh,
              tooltip: context.tr('تحديث المحادثة'),
              icon: const Icon(Icons.refresh),
            ),
          if (item != null)
            PopupMenuButton<bool>(
              enabled: !_busy,
              tooltip: context.tr('خيارات المحادثة'),
              onSelected: (block) => _leave(item, block),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: false,
                  child: Text(context.tr('إغلاق المحادثة')),
                ),
                PopupMenuItem(
                  value: true,
                  child: Text(context.tr('حظر الشخصية')),
                ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: inbox?.isLoading == true
                ? const CircularProgressIndicator()
                : item == null
                ? PilotStatus(
                    error: inbox?.error,
                    retry: inbox?.hasError == true ? refresh : null,
                  )
                : ref
                      .watch(messagesProvider(item.id))
                      .when(
                        skipLoadingOnRefresh: false,
                        data: (messages) => _conversation(item, messages),
                        error: (e, _) => PilotStatus(error: e, retry: refresh),
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                      ),
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.readItems,
    required this.onReport,
  });
  final List<ReaderItem> Function(WidgetRef) readItems;
  final ChatMessage message;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final mine = message.mine;
    final foreground = mine ? colors.onPrimary : colors.onSurface;
    final translate = TranslationReaderButton(
      key: ValueKey('translate-chat-${message.id}'),
      startId: message.id,
      items: readItems,
    );
    const round = Radius.circular(20);
    const tail = Radius.circular(5);
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(message.created.toLocal()),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return LayoutBuilder(
      builder: (context, bounds) => Align(
        alignment: mine
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: bounds.maxWidth * .86 + 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (mine) translate,
              Flexible(
                child: Container(
                  decoration: BoxDecoration(
                    color: mine ? colors.primary : colors.surface,
                    border: mine
                        ? null
                        : Border.all(color: colors.outlineVariant),
                    borderRadius: BorderRadiusDirectional.only(
                      topStart: round,
                      topEnd: round,
                      bottomStart: mine ? round : tail,
                      bottomEnd: mine ? tail : round,
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        message.body,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 16,
                          height: 1.65,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        time,
                        style: TextStyle(
                          color: mine ? foreground : colors.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (!mine) ...[
                translate,
                IconButton(
                  key: ValueKey('report-chat-${message.id}'),
                  tooltip: context.tr('إبلاغ عن الرسالة'),
                  onPressed: onReport,
                  icon: const Icon(Icons.outlined_flag_rounded, size: 19),
                  color: colors.onSurfaceVariant,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
