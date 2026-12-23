import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../identity/character_scene.dart';
import '../impact/impact.dart';
import '../impact/impact_picker.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../scenarios/catalog.dart';
import '../topics/topics.dart';
import 'actions.dart';
import 'author.dart';
import 'encounters.dart';
import 'compose.dart';
import 'withdraw_entry.dart';
import 'entry_card.dart';
import 'reading_body.dart';
import 'state.dart';

part 'encounter_story.dart';
part 'encounter_portrait.dart';
part 'encounter_comparison.dart';

/// Resolve the author's visible conversations on demand. A link from a
/// locked answer or an expired suggestion cannot reopen the reading route.
Future<void> showEncounters(
  BuildContext context, {
  required String memberId,
  String? sourceAnswerId,
  bool fromProfile = false,
  bool fromDiscovery = false,
  bool browse = false,
  String? firstReplyId,
}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final board = scope.read(communityProvider).asData?.value;
  final owner = board?.me?.id;
  if (board == null || owner == null) return;
  final access = _EntryPoint(
    repository: scope.read(repositoryProvider),
    owner: owner,
    sourceAnswerId: sourceAnswerId,
    fromProfile: fromProfile,
    fromDiscovery: fromDiscovery,
    browse:
        browse &&
        memberId != owner &&
        sourceAnswerId == null &&
        !fromProfile &&
        !fromDiscovery,
  );
  if (!access.allows(access.repository, board, memberId)) return;
  final rows = encountersFor(board, memberId);
  final first = firstReplyId == null
      ? rows.firstOrNull
      : rows.where((row) => row.response.id == firstReplyId).firstOrNull;
  if (first == null) return;
  final initial = _Cursor(first.response);
  await pushPage<void>(context, (_) => _Reader(access, initial), private: true);
}

/// No popularity signal or profile attributes affect the order. Only people
/// who replied to someone else in currently readable threads are eligible.
List<String> encounterAuthors(Community board) {
  final unique = <String>{};
  for (final root in board.threads) {
    for (final entry in board.replies[root.id]?.reversed ?? const <Entry>[]) {
      if (entry.authorId == board.me?.id) continue;
      final target = board.entries[entry.replyTo] ?? root;
      if (target.authorId == entry.authorId) continue;
      // Begin with the exchange that has two sides, when visible. The
      // selected person's reply still has to be readable in its own context.
      if (entry.replyTo != null &&
          target.authorId != board.me?.id &&
          target.authorId != root.authorId &&
          target.replyTo == null) {
        unique.add(target.authorId);
      }
      unique.add(entry.authorId);
    }
  }
  return unique.toList(growable: false);
}

class _EntryPoint {
  const _EntryPoint({
    required this.repository,
    required this.owner,
    required this.sourceAnswerId,
    required this.fromProfile,
    required this.fromDiscovery,
    required this.browse,
  });
  final CommunityRepository repository;
  final String owner;
  final String? sourceAnswerId;
  final bool fromProfile, fromDiscovery, browse;

  bool allows(CommunityRepository current, Community? board, String person) {
    if (!identical(current, repository) ||
        !current.demo ||
        board == null ||
        board.me?.id != owner ||
        !board.members.containsKey(person)) {
      return false;
    }
    if (fromDiscovery &&
        (!board.discoverable ||
            !board.suggestions.any((e) => e.memberId == person))) {
      return false;
    }
    final source = sourceAnswerId;
    if (source == null) return true;
    final day = board.scenario;
    return day != null &&
        day.dayId == dayIdFor(DateTime.now()) &&
        day.mine?.authorId == owner &&
        day.others.any((a) => a.id == source && a.authorId == person);
  }
}

/// Store only the identity of the current reply. Text, follow-ups and
/// counts are recalculated from the live board, even after returning.
class _Cursor {
  _Cursor(Entry e)
    : person = e.authorId,
      reply = e.id,
      root = e.parent!,
      created = e.created;
  final String person, reply, root;
  final DateTime created;
  bool matches(Entry? e) =>
      e?.authorId == person &&
      e?.id == reply &&
      e?.parent == root &&
      e?.created == created;
}

class _Reader extends ConsumerStatefulWidget {
  const _Reader(this.access, this.initial);
  final _EntryPoint access;
  final _Cursor initial;
  @override
  ConsumerState<_Reader> createState() => _ReaderState();
}

class _ReaderState extends ConsumerState<_Reader> {
  late _Cursor cursor = widget.initial;
  bool revoked = false;
  String? sentId;
  _EntryPoint get access => widget.access;
  bool get self => cursor.person == access.owner;
  bool allowed(CommunityRepository repo, Community? board) {
    if (!access.allows(repo, board, cursor.person) ||
        !cursor.matches(board?.entries[cursor.reply])) {
      revoked = true;
    }
    return !revoked;
  }

  Community? current(_Cursor selected) {
    if (!mounted || !canOpenPage(context) || selected != cursor) return null;
    final board = ref.read(communityProvider).asData?.value;
    return allowed(ref.read(repositoryProvider), board) ? board : null;
  }

  void select(_Cursor selected, Entry destination) {
    final board = current(selected);
    if (board == null ||
        (!access.browse && destination.authorId != selected.person)) {
      return;
    }
    final next = _Cursor(destination);
    if (!next.matches(board.entries[next.reply]) ||
        (access.browse && next.person == access.owner)) {
      return;
    }
    setState(() {
      cursor = next;
      sentId = null;
    });
  }

  Future<void> respond(_Cursor selected) async {
    final board = current(selected);
    if (board == null || self) return;
    final root = board.entries[selected.root];
    if (root == null) return;
    final sent = await compose(
      context,
      parent: root,
      replyTo: selected.reply,
      anonymousContext: true,
    );
    if (!mounted || !sent) return;
    final latest = current(selected);
    if (latest == null) return;
    final reply = latest.replies[root.id]
        ?.where(
          (r) =>
              r.authorId == access.owner &&
              r.replyTo == selected.reply &&
              !board.entries.containsKey(r.id),
        )
        .firstOrNull;
    if (reply != null) setState(() => sentId = reply.id);
  }

  Future<void> portrait(_Cursor selected) async {
    final board = current(selected);
    if (board == null || portraitFor(board, selected.person).length < 2) return;
    final choice = await pushPage<_Cursor>(
      context,
      (_) => _Portrait(access: access, source: selected),
      private: true,
    );
    if (!mounted || choice == null || choice.person != selected.person) return;
    final latest = current(selected);
    if (latest == null) return;
    final picked = portraitFor(
      latest,
      selected.person,
    ).where((row) => choice.matches(row.response)).firstOrNull;
    if (picked == null) return;
    if (selected.matches(picked.response)) {
      // Preserve the confirmation of a response we have just submitted.
      return;
    }
    select(selected, picked.response);
  }

  Future<void> compare(_Cursor selected) async {
    final live = current(selected);
    if (live == null || !access.browse) return;
    final focus = encountersFor(
      live,
      selected.person,
    ).where((row) => selected.matches(row.response)).firstOrNull;
    if (focus == null) return;
    final peers = parallelEncounters(live, focus);
    if (peers.isEmpty) return;
    final pick = await pushPage<_PairChoice>(
      context,
      (_) => _Comparison(
        access: access,
        source: selected,
        prompt: focus.prompt.id,
        alternatives: [for (final row in peers) _Cursor(row.response)],
      ),
      private: true,
    );
    if (!mounted || pick == null) return;
    final latest = current(selected);
    if (latest == null) return;
    final peer = parallelEncounters(
      latest,
      focus,
    ).where((row) => pick.peer.matches(row.response)).firstOrNull;
    if (peer == null) return;
    // The picked reply may be in a different discussion. Verify the
    // original pair and its second context again after the route returns.
    if (pick.choice.matches(peer.response)) {
      select(selected, peer.response);
      return;
    }
    if (pick.choice.matches(focus.response)) return;
    final shared = nextSharedSituation(latest, focus, peer);
    if (shared == null) return;
    for (final row in [shared.$1, shared.$2]) {
      if (pick.choice.matches(row.response)) {
        select(selected, row.response);
        return;
      }
    }
  }

  Future<void> block(_Cursor selected) async {
    if (current(selected) == null || self) return;
    final confirm = await showPageDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(dialog.tr('حظر الشخصية')),
        content: Text(
          dialog.tr('مش هتشوفوا مشاركات بعض. تقدر ترجع عن الحظر من «شخصيتي».'),
        ),
        actions: [
          TextButton(
            onPressed: () => closePage(dialog, false),
            child: Text(dialog.tr('إلغاء')),
          ),
          FilledButton(
            key: const ValueKey('encounter-confirm-block'),
            onPressed: () => closePage(dialog, true),
            child: Text(dialog.tr('تأكيد الحظر')),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true || current(selected) == null) return;
    await tryAction(
      context,
      () => ref.read(communityProvider.notifier).block(selected.person, true),
      success: context.tr('تم الحظر.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      communityProvider,
      (_, next) => allowed(ref.read(repositoryProvider), next.asData?.value),
    );
    ref.listen(
      repositoryProvider,
      (_, next) => allowed(next, ref.read(communityProvider).asData?.value),
    );
    final repo = ref.watch(repositoryProvider);
    final board = ref.watch(communityProvider).asData?.value;
    final selected = cursor;
    final rows = allowed(repo, board) && board != null
        ? encountersFor(board, selected.person)
        : const <Encounter>[];
    final i = rows.indexWhere((item) => selected.matches(item.response));
    final ready = i >= 0;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      key: const ValueKey('encounter-reader'),
      appBar: AppBar(
        title: Text(
          self ? context.tr('ردودي في سياقها') : context.tr('مواقف وردود'),
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          key: const ValueKey('encounter-close'),
          tooltip: context.tr('رجوع'),
          onPressed: () => closePage(context),
          icon: const BackButtonIcon(),
        ),
        actions: [
          if (ready && !self)
            IconButton(
              key: const ValueKey('encounter-block'),
              tooltip: context.tr('حظر الشخصية'),
              onPressed: () => block(selected),
              icon: Icon(
                Icons.block_rounded,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: !ready || board == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    context.tr('المشاركات دي مبقتش متاحة.'),
                    key: const ValueKey('encounter-unavailable'),
                  ),
                ),
              )
            : _content(board, rows, i, selected),
      ),
    );
  }

  Widget _content(
    Community board,
    List<Encounter> rows,
    int index,
    _Cursor selected,
  ) {
    final authors = access.browse ? encounterAuthors(board) : const <String>[];
    final item = rows[index];
    final alt = authors.length > 1
        ? authors[(authors.indexOf(selected.person) + 1) % authors.length]
        : null;
    final day = board.scenario;
    final source = access.sourceAnswerId == null
        ? null
        : day?.others
              .where((answer) => answer.id == access.sourceAnswerId)
              .firstOrNull;
    final choice = source == null
        ? null
        : day?.scenario.options[source.optionId];
    final narrow = MediaQuery.sizeOf(context).width < 420;
    final wide =
        MediaQuery.sizeOf(context).width >= 960 &&
        MediaQuery.textScalerOf(context).scale(15) <= 21;
    final story = _Story(
      key: ValueKey((selected.person, selected.reply)),
      encounter: item,
      tail: conversationTail(board, item),
      confirmation:
          sentId != null && board.entries[sentId]?.replyTo == selected.reply
          ? replyConfirmation(ProviderScope.containerOf(context, listen: false))
          : null,
      respond: self ? null : () => respond(selected),
      self: self,
      wide: wide,
      inspect: () {
        if (current(selected) != null) {
          ThreadPage.openEntry(context, item.response);
        }
      },
    );
    final actions = _StoryActions(
      previous: index == 0
          ? null
          : () => select(selected, rows[index - 1].response),
      next: index + 1 >= rows.length
          ? null
          : () => select(selected, rows[index + 1].response),
      showNavigation: rows.length > 1,
      reveal: self
          ? null
          : () {
              if (current(selected) == null) return;
              if (access.fromProfile) {
                closePage(context);
                return;
              }
              showAuthor(context, selected.person);
            },
      another: alt == null
          ? null
          : () {
              final live = current(selected);
              if (live == null) return;
              final next = encountersFor(live, alt).firstOrNull;
              if (next != null) select(selected, next.response);
            },
    );
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 1000 : 660),
        child: SingleChildScrollView(
          key: ValueKey(('encounter-scroll', selected.person, selected.reply)),
          primary: false,
          padding: EdgeInsets.fromLTRB(
            narrow ? 14 : 24,
            wide ? 32 : 16,
            narrow ? 14 : 24,
            32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ReadingGuide(
                self: self,
                compare:
                    access.browse && parallelEncounters(board, item).isNotEmpty
                    ? () => compare(selected)
                    : null,
                source: source == null ? null : day?.scenario.title,
                choice: choice,
                index: index,
                total: rows.length,
              ),
              if (rows.length > 1 &&
                  portraitFor(board, selected.person).length > 1)
                _PortraitLink(self: self, open: () => portrait(selected)),
              const SizedBox(height: 16),
              story,
              const SizedBox(height: 16),
              actions,
            ],
          ),
        ),
      ),
    );
  }
}
