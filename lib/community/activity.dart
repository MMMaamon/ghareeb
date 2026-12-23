import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../identity/avatar.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../topics/topics.dart';
import 'actions.dart';
import 'activity_state.dart';
import 'author.dart';
import 'entry_card.dart';
import 'state.dart';

part 'activity_row.dart';

void openActivity(BuildContext context) {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final owner = scope.read(communityProvider).asData?.value.me?.id;
  if (owner == null) return;
  final repository = scope.read(repositoryProvider);
  unawaited(pushPage<void>(context, (_) => _ActivityPage(repository, owner)));
}

class ActivityButton extends ConsumerWidget {
  const ActivityButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = unreadActivityCount(ref);
    final c = Theme.of(context).colorScheme;
    return Tooltip(
      message: context.tr('النشاط'),
      excludeFromSemantics: true,
      child: ListTile(
        minTileHeight: 50,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        minLeadingWidth: 24,
        horizontalTitleGap: 10,
        onTap: () => openActivity(context),
        title: Text(
          context.tr('النشاط'),
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        leading: const Icon(Icons.notifications_none_rounded, size: 25),
        trailing: count > 0
            ? Badge.count(
                count: count,
                maxCount: 99,
                backgroundColor: c.primary,
                textColor: c.onPrimary,
              )
            : null,
      ),
    );
  }
}

class _ActivityPage extends ConsumerStatefulWidget {
  const _ActivityPage(this.repository, this.owner);
  final CommunityRepository repository;
  final String owner;

  @override
  ConsumerState<_ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends ConsumerState<_ActivityPage> {
  bool unreadOnly = false;
  final positions = PageStorageBucket();

  void _select(bool value) {
    if (mounted && unreadOnly != value) setState(() => unreadOnly = value);
  }

  bool get _active =>
      mounted &&
      canOpenPage(context) &&
      identical(ref.read(repositoryProvider), widget.repository) &&
      ref.read(communityProvider).asData?.value.me?.id == widget.owner;

  Future<void> _refresh() async {
    if (!mounted ||
        !canOpenPage(context) ||
        !identical(ref.read(repositoryProvider), widget.repository)) {
      return;
    }
    final board = ref.read(communityProvider);
    if (board.hasValue && board.value?.me?.id != widget.owner) return;
    await tryAction(context, ref.read(communityProvider.notifier).refresh);
  }

  // Re-read the visible list before acting. A block, an unsave, or an
  // account switch may have happened since the previous frame.
  bool _visible(ReplyActivity row) =>
      _active &&
      ref
          .read(activityProvider)
          .any(
            (current) =>
                current.reply.id == row.reply.id &&
                current.thread.id == row.thread.id &&
                current.author.id == row.author.id,
          );

  void _markAll() {
    if (!_active) return;
    final ids = ref.read(activityProvider).map((row) => row.reply.id);
    unawaited(
      tryAction(
        context,
        () => ref.read(readRepliesProvider.notifier).mark(ids),
      ),
    );
  }

  void _writeReceipt(String id, bool read) {
    final receipts = ref.read(readRepliesProvider.notifier);
    unawaited(
      tryAction(
        context,
        () => read ? receipts.mark([id]) : receipts.markUnread(id),
      ),
    );
  }

  void _open(ReplyActivity row) {
    if (!_visible(row)) return;
    _writeReceipt(row.reply.id, true);
    unawaited(ThreadPage.openEntry(context, row.reply));
  }

  void _author(ReplyActivity row) {
    if (!_visible(row)) return;
    unawaited(showAuthor(context, row.author.id));
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(communityProvider);
    final repository = ref.watch(repositoryProvider);
    if (!identical(repository, widget.repository) ||
        (board.hasValue && board.value?.me?.id != widget.owner)) {
      return Scaffold(
        appBar: AppBar(title: Text(context.tr('النشاط'))),
        body: Center(child: Text(context.tr('انتهت الجلسة.'))),
      );
    }
    final activity = ref.watch(activityProvider);
    final read = ref.watch(readRepliesProvider);
    final unread = activity
        .where((a) => !read.contains(a.reply.id))
        .toList(growable: false);
    final rows = unreadOnly ? unread : activity;
    final c = Theme.of(context).colorScheme;
    return PopScope<void>(
      canPop: !unreadOnly,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _select(false);
      },
      child: Scaffold(
        backgroundColor: MediaQuery.sizeOf(context).width <= 710
            ? c.surface
            : null,
        appBar: AppBar(
          title: Text(context.tr('النشاط')),
          actions: [
            if (unread.isNotEmpty)
              IconButton(
                tooltip: context.tr('تحديد الكل كمقروء'),
                onPressed: _markAll,
                icon: const Icon(Icons.done_all_rounded),
              ),
            IconButton(
              tooltip: context.tr('تحديث النشاط'),
              onPressed: board.isLoading ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 710),
              child: Material(
                color: c.surface,
                child: Column(
                  children: [
                    _ActivityTabs(
                      unreadOnly: unreadOnly,
                      unreadCount: unread.length,
                      onChanged: _select,
                    ),
                    Expanded(child: _list(board, rows, read)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _list(
    AsyncValue<Community> board,
    List<ReplyActivity> rows,
    Set<String> read,
  ) {
    final today = _calendarDay(DateTime.now());
    final count = rows.isEmpty ? 1 : rows.length;
    final demo = widget.repository.demo;
    String section(int i) {
      final age = today.difference(_calendarDay(rows[i].reply.created)).inDays;
      return switch (age) {
        <= 0 => tr('النهارده'),
        1 => tr('امبارح'),
        < 7 => tr('آخر أسبوع'),
        _ => tr('أقدم'),
      };
    }

    return PageStorage(
      bucket: positions,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView.builder(
          key: PageStorageKey(unreadOnly ? 'inbox-unread' : 'inbox-all'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 28),
          itemCount: count + 1,
          itemBuilder: (context, i) {
            if (i == count) return _DeviceNote(demo: demo);
            if (rows.isEmpty) return _empty(board);
            final row = rows[i];
            final heading = section(i);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (i == 0 || section(i - 1) != heading)
                  Semantics(
                    header: true,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                      child: Text(
                        heading,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                _ReplyTile(
                  key: ValueKey('activity-${row.reply.id}'),
                  item: row,
                  unread: !read.contains(row.reply.id),
                  onTap: () => _open(row),
                  onAuthor: demo ? () => _author(row) : null,
                  onReadChanged: (value) {
                    if (_visible(row)) _writeReceipt(row.reply.id, value);
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _empty(AsyncValue<Community> board) {
    if (board.isLoading) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (board.hasError) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(errorText(board.error!), textAlign: TextAlign.center),
            TextButton(onPressed: _refresh, child: Text(tr('جرّب تاني'))),
          ],
        ),
      );
    }
    return _EmptyActivity(
      unreadOnly: unreadOnly,
      onShowAll: () => _select(false),
    );
  }
}

class _DeviceNote extends StatelessWidget {
  const _DeviceNote({required this.demo});
  final bool demo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 12, 22, 6),
    child: Text(
      demo
          ? context.tr('التجربة محلية. حالة القراءة على الجهاز ده بس.')
          : context.tr('حالة القراءة على الجهاز ده بس.'),
      style: TextStyle(
        fontSize: 13,
        height: 1.6,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      textAlign: TextAlign.center,
    ),
  );
}

// Compare local calendar dates on a fixed-length day, including across DST.
DateTime _calendarDay(DateTime value) {
  final local = value.toLocal();
  return DateTime.utc(local.year, local.month, local.day);
}

class _ActivityTabs extends StatelessWidget {
  const _ActivityTabs({
    required this.unreadOnly,
    required this.unreadCount,
    required this.onChanged,
  });
  final bool unreadOnly;
  final int unreadCount;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget tab(bool filter, String label) {
      final selected = filter == unreadOnly;
      return Expanded(
        flex: filter ? 3 : 2,
        child: Semantics(
          button: true,
          selected: selected,
          child: InkWell(
            key: ValueKey(filter ? 'activity-unread' : 'activity-all'),
            onTap: () => onChanged(filter),
            child: Container(
              alignment: Alignment.center,
              constraints: const BoxConstraints(minHeight: 50),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    width: 2.5,
                    color: selected ? c.primary : Colors.transparent,
                  ),
                ),
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: selected ? c.primary : c.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tab(false, context.tr('الكل')),
              tab(true, context.tr('غير المقروءة ({0})', [unreadCount])),
            ],
          ),
        ),
        const Divider(),
      ],
    );
  }
}

class _EmptyActivity extends StatelessWidget {
  const _EmptyActivity({required this.unreadOnly, required this.onShowAll});
  final bool unreadOnly;
  final VoidCallback onShowAll;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(26, 46, 26, 14),
      child: Column(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: c.primaryContainer,
            child: Icon(
              unreadOnly
                  ? Icons.done_all_rounded
                  : Icons.notifications_none_rounded,
              color: c.onPrimaryContainer,
              size: 34,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            unreadOnly
                ? context.tr('مفيش ردود غير مقروءة.')
                : context.tr('هنا هتشوف ردود الناس'),
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          if (!unreadOnly)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                context.tr(
                  'احفظ نقاش عشان تشوف كل ردوده، حتى اللي اتكتبت قبل الحفظ. هتلاقي كمان الردود على مشاركاتك والردود الجديدة في نقاش شاركت فيه.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.7, color: c.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: unreadOnly ? onShowAll : () => closePage(context),
            child: Text(
              unreadOnly ? context.tr('عرض كل الردود') : context.tr('رجوع'),
            ),
          ),
        ],
      ),
    );
  }
}
