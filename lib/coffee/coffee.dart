import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/actions.dart';
import '../community/state.dart';
import '../data/models.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import 'cafe_activity.dart';
import 'cafe_composer.dart';
import 'cafe_index.dart';
import 'cafe_lobby.dart';
import 'cafe_room.dart';
import 'cafe_session.dart';
import 'cafe_sheets.dart';
import 'cafe_translation.dart';

const coffeeEnabled = bool.fromEnvironment(
  'GHAREEB_COFFEE',
  defaultValue: true,
);

class CoffeeButton extends ConsumerWidget {
  const CoffeeButton({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!coffeeEnabled || !ref.watch(repositoryProvider).demo) {
      return const SizedBox.shrink();
    }
    final me = ref.watch(communityProvider).asData?.value.me;
    if (me == null) return const SizedBox.shrink();
    void enter() {
      final repository = ref.read(repositoryProvider);
      if (!repository.demo ||
          ref.read(communityProvider).asData?.value.me?.id != me.id) {
        return;
      }
      final seat = CafeSeat(me.id, repository);
      pushPage<void>(
        context,
        (_) => ScaffoldMessenger(child: _Room(seat: seat)),
      );
    }

    final label = context.tr('قهوة غريب · تجربة محلية');
    const key = ValueKey('coffee-open');
    final c = Theme.of(context).colorScheme;
    if (compact) {
      return IconButton(
        key: key,
        tooltip: label,
        onPressed: enter,
        icon: DecoratedBox(
          decoration: BoxDecoration(
            color: c.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(
              Icons.local_cafe_rounded,
              color: c.onPrimaryContainer,
              size: 20,
            ),
          ),
        ),
      );
    }
    return Tooltip(
      message: label,
      child: TextButton.icon(
        key: key,
        style: TextButton.styleFrom(
          backgroundColor: c.primaryContainer,
          foregroundColor: c.onPrimaryContainer,
        ),
        icon: const Icon(Icons.local_cafe_rounded, size: 19),
        label: Text(context.tr('قهوة غريب')),
        onPressed: enter,
      ),
    );
  }
}

class _Room extends ConsumerStatefulWidget {
  const _Room({required this.seat});
  final CafeSeat seat;
  @override
  ConsumerState<_Room> createState() => _RoomState();
}

class _RoomState extends ConsumerState<_Room> {
  bool _consent = false;
  bool _joined = false;
  bool _editingOwn = false;
  int _editorRevision = 0;
  final _sent = <String, GlobalKey>{};
  GlobalKey _anchor(String target) =>
      _sent.putIfAbsent(target, () => GlobalKey());
  final _scroll = ScrollController();
  CafeController get _controller => ref.read(cafeSession(widget.seat).notifier);
  CafeState get _current => ref.read(cafeSession(widget.seat));

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    if (!canOpenPage(context)) return;
    if (_joined && _controller.hasText && !await confirmCafeExit(context)) {
      return;
    }
    if (mounted) closePage(context);
  }

  void _resetPosition() {
    FocusManager.instance.primaryFocus?.unfocus();
    _editingOwn = false;
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _table(int value) {
    if (value == _current.tableIndex || !canOpenPage(context)) return;
    _resetPosition();
    _controller.chooseTable(value);
  }

  Future<void> _switch() async {
    final picked = await pickCafeTable(context, _current);
    if (mounted && picked != null) _table(picked);
  }

  void _question(int value) {
    if (value == _current.index || !canOpenPage(context)) return;
    _resetPosition();
    _controller.chooseQuestion(value);
  }

  void _reply(CafeKey key) {
    if (!canOpenPage(context) || !_controller.accepts(key)) return;
    setState(() => _editingOwn = key.target == ownAnswer);
    _controller.target(key);
  }

  void _cancel() {
    FocusScope.of(context).unfocus();
    setState(() => _editingOwn = false);
    _controller.cancel();
  }

  void _delete(CafeKey key) {
    if (!canOpenPage(context)) return;
    if (key == _current.current) _editingOwn = false;
    _controller.delete(key);
  }

  void _discardDraft(CafeKey key) {
    if (!mounted || _current.revoked || !_controller.pending.containsKey(key)) {
      return;
    }
    if (_current.current == key) {
      _editorRevision++;
      _editingOwn = false;
      _controller.cancel();
    }
    _controller.discard(key);
  }

  Future<void> _index() async {
    if (!canOpenPage(context)) return;
    final location = await openCafeIndex(context, widget.seat, _discardDraft);
    if (!mounted || location == null || !canOpenPage(context)) return;
    final key = location.key;
    final section = location.section;
    if (section == CafeSection.sent && !_current.messages.containsKey(key)) {
      return;
    }
    if (section == CafeSection.likes && !_current.likes.contains(key)) return;
    final resume = section == CafeSection.drafts;
    if (!_controller.jump(key, resume: resume)) return;
    _resetPosition();
    _editingOwn = resume && key.target == ownAnswer;
    if (section == CafeSection.sent) _reveal(key);
    if (section == CafeSection.likes || (resume && key.target != ownAnswer)) {
      _reveal(key, original: true);
    }
  }

  bool _submit(CafeKey key, String text) {
    if (!canOpenPage(context) || !_controller.submit(key, text)) return false;
    _editingOwn = false;
    FocusScope.of(context).unfocus();
    _reveal(key);
    return true;
  }

  void _reveal(CafeKey key, {bool original = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _current.topic.id != key.topic ||
          !_controller.accepts(key)) {
        return;
      }
      final sent = _anchor(
        original ? 'post-${key.target}' : key.target,
      ).currentContext;
      if (sent != null) {
        Scrollable.ensureVisible(
          sent,
          alignment: .5,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _more(CafeKey key, Member person) async {
    final action = await cafeSafetyMenu(
      context,
      person,
      canReport: _controller.accepts(key),
    );
    if (!mounted || action == null || !canOpenPage(context)) return;
    if (!widget.seat.accepts(
      ref.read(repositoryProvider),
      ref.read(communityProvider).asData?.value,
    )) {
      return;
    }
    if (action == CafeSafety.block) {
      await changeBlock(context, ref, person);
    } else if (_controller.accepts(key)) {
      final reason = await cafeReportReason(context);
      if (mounted && reason != null) _controller.report(key, reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(communityProvider).asData?.value;
    final repo = ref.watch(repositoryProvider);
    final session = ref.watch(cafeSession(widget.seat));
    final me = board?.me;
    if (!coffeeEnabled ||
        session.revoked ||
        board == null ||
        me == null ||
        !widget.seat.accepts(repo, board)) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.tr('الجلسة غير متاحة.'))),
      );
    }
    if (!_joined) {
      return CafeLobby(
        table: session.tableIndex,
        consent: _consent,
        select: _table,
        onConsent: (v) => setState(() => _consent = v),
        join: () {
          if (_consent && canOpenPage(context)) setState(() => _joined = true);
        },
      );
    }
    final key = session.current;
    final members = board.members;
    final ownSent = session.messages.containsKey(session.key(ownAnswer));
    final answered = ownSent && !_editingOwn && key.target == ownAnswer;
    final next = (session.index + 1) % session.table.topics.length;
    final showIndexLabel =
        MediaQuery.sizeOf(context).width >= 376 &&
        MediaQuery.textScalerOf(context).scale(14) < 17;
    final translation = CafeTranslation(widget.seat, key);
    final room = CafeRoom(
      translation: translation,
      session: session,
      me: me,
      members: members,
      scroll: _scroll,
      chooseQuestion: _question,
      selectTable: _table,
      more: _more,
      like: _controller.like,
      reply: _reply,
      delete: _delete,
      composer: answered
          ? CafeAnswered(
              onNext: () => _question(next),
              onReveal: () {
                if (_anchor(ownAnswer).currentContext case final c?) {
                  Scrollable.ensureVisible(c, alignment: .5);
                }
              },
            )
          : CafeComposer(
              key: ValueKey((key, _editingOwn, _editorRevision)),
              translation: translation,
              target: members[key.target],
              id: key.target,
              hint: session.topic.hint,
              initial: _controller.draft,
              editing: session.messages.containsKey(key),
              onChanged: (text) => _controller.write(key, text),
              onCancel: _cancel,
              onSend: (text) => _submit(key, text),
            ),
      anchor: _anchor,
    );
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Tooltip(
            message: context.tr('اختار ترابيزة تانية'),
            child: TextButton(
              key: const ValueKey('coffee-switch'),
              onPressed: _switch,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (MediaQuery.sizeOf(context).width >= 430) ...[
                    const Icon(Icons.local_cafe_rounded, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      session.table.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const Icon(Icons.expand_more_rounded, size: 20),
                ],
              ),
            ),
          ),
          actions: [
            if (showIndexLabel)
              TextButton.icon(
                key: const ValueKey('coffee-index'),
                onPressed: _index,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.primaryContainer,
                  foregroundColor: Theme.of(
                    context,
                  ).colorScheme.onPrimaryContainer,
                ),
                icon: const Icon(Icons.view_agenda_outlined, size: 17),
                label: Text(
                  context.tr('قعدتي'),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              )
            else
              IconButton(
                key: const ValueKey('coffee-index'),
                tooltip: context.tr('قعدتي'),
                onPressed: _index,
                icon: const Icon(Icons.view_agenda_outlined),
              ),
            IconButton(
              key: const ValueKey('coffee-next'),
              tooltip: context.tr('السؤال التالي'),
              onPressed: () => _question(next),
              icon: const Icon(Icons.arrow_forward_rounded),
            ),
            IconButton(
              key: const ValueKey('coffee-leave'),
              tooltip: context.tr('مغادرة ومسح الجلسة'),
              onPressed: _leave,
              icon: const Icon(Icons.logout_rounded),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(top: false, child: room),
      ),
    );
  }
}
