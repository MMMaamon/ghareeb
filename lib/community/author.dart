import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../identity/avatar.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../topics/topics.dart';
import 'entry_card.dart';
import 'encounters.dart';
import 'encounter_reader.dart';
import 'reading_body.dart';
import 'post_artwork.dart';
import 'state.dart';

part 'author_content.dart';
part 'author_cover.dart';

/// This is a different view of the local feed, never a member lookup.
/// Keep only the route's scope and IDs, not snapshots of people's writing.
class _Access {
  _Access(this.repository, this.reader, this.author, this.fromDiscovery);
  final CommunityRepository repository;
  final String reader, author;
  final bool fromDiscovery;

  bool _revoked = false;

  bool allows(CommunityRepository current, Community? board) {
    if (!_revoked && !_visible(current, board)) _revoked = true;
    return !_revoked;
  }

  bool _visible(CommunityRepository current, Community? board) {
    if (!current.demo ||
        !identical(current, repository) ||
        board == null ||
        board.me?.id != reader ||
        reader == author ||
        !board.members.containsKey(author)) {
      return false;
    }
    if (fromDiscovery &&
        (!board.discoverable ||
            !board.suggestions.any((s) => s.memberId == author))) {
      return false;
    }
    return board.entries.values.any((post) => post.authorId == author);
  }
}

// A thread byline may point back to a profile underneath it. Index live
// routes only in their own navigator. Never use a revoked page as a shortcut.
final _authorRoutes = Expando<Map<_Access, ModalRoute<Object?>>>();

Future<void> showAuthor(
  BuildContext context,
  String authorId, {
  bool fromDiscovery = false,
}) async {
  if (!canOpenPage(context)) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final board = scope.read(communityProvider).asData?.value;
  final owner = board?.me?.id;
  if (owner == null) return;
  final repo = scope.read(repositoryProvider);
  final gate = _Access(repo, owner, authorId, fromDiscovery);
  if (!gate.allows(repo, board)) return;
  final navigator = Navigator.of(context);
  final routes = _authorRoutes[navigator] ??= {};
  for (final link in routes.entries) {
    final access = link.key;
    final route = link.value;
    if (access.author == authorId &&
        access.fromDiscovery == fromDiscovery &&
        route.isActive &&
        route.navigator == navigator &&
        access.allows(repo, board)) {
      navigator.popUntil(
        (r) => r == route || r.popDisposition != RoutePopDisposition.pop,
      );
      return;
    }
  }
  // A lazy byline can disappear as a thread is scrolled or resized. Link
  // against its stable scaffold only when the source actually is a thread.
  final origin = context.findAncestorWidgetOfExactType<ThreadPage>() == null
      ? null
      : Scaffold.maybeOf(context)?.context;
  await pushPage<void>(
    context,
    (_) => _AuthorPage(gate, linkedFrom: origin),
    private: true,
  );
}

enum _Filter {
  all('الكل'),
  posts('منشورات'),
  replies('ردود');

  const _Filter(this._label);
  final String _label;
  String get label => tr(_label);
  bool matches(Entry e) => this == all || (this == posts) == (e.parent == null);
}

class _AuthorPage extends ConsumerStatefulWidget {
  const _AuthorPage(this.gate, {required this.linkedFrom});
  final BuildContext? linkedFrom;
  final _Access gate;
  @override
  ConsumerState<_AuthorPage> createState() => _AuthorPageState();
}

class _AuthorPageState extends ConsumerState<_AuthorPage> {
  _Filter selected = _Filter.all;
  String? topic;
  _Access get gate => widget.gate;
  Map<_Access, ModalRoute<Object?>>? _routes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routes?.remove(gate);
    _routes = _authorRoutes[Navigator.of(context)];
    _routes?[gate] = ModalRoute.of<Object?>(context)!;
  }

  @override
  void dispose() {
    _routes?.remove(gate);
    super.dispose();
  }

  Future<void> _open(Entry entry) async {
    if (!mounted || !canOpenPage(context)) return;
    final board = ref.read(communityProvider).asData?.value;
    if (!gate.allows(ref.read(repositoryProvider), board)) return;
    // Keep this page and its scroll offset underneath a new thread. If a
    // matching discussion already exists, its route owns the reading place.
    await ThreadPage.openEntry(context, entry, linkedFrom: widget.linkedFrom);
  }

  @override
  Widget build(BuildContext context) {
    // Revoke even if a block and unblock are merged into one rendered frame.
    ref.listen(communityProvider, (_, state) {
      gate.allows(ref.read(repositoryProvider), state.asData?.value);
    });
    ref.listen(repositoryProvider, (_, repo) {
      gate.allows(repo, ref.read(communityProvider).asData?.value);
    });
    final repo = ref.watch(repositoryProvider);
    final board = ref.watch(communityProvider).asData?.value;
    final revoked = !gate.allows(repo, board);
    return Scaffold(
      key: const ValueKey('author-page'),
      appBar: AppBar(
        title: Text(context.tr('مشاركات وردود')),
        leading: IconButton(
          key: const ValueKey('author-close'),
          tooltip: context.tr('رجوع'),
          icon: const BackButtonIcon(),
          onPressed: () => closePage(context),
        ),
      ),
      body: SafeArea(
        child: revoked || board == null
            ? Center(
                child: Text(
                  context.tr('المشاركات دي مبقتش متاحة.'),
                  key: ValueKey('author-unavailable'),
                ),
              )
            : _entries(context, board),
      ),
    );
  }

  Widget _entries(BuildContext context, Community board) {
    final author = board.members[gate.author]!;
    final visible = board.entries.values
        .where((e) => e.authorId == author.id)
        .toList();
    String category(Entry e) => (board.entries[e.parent] ?? e).topic;
    final available = visible.map(category).where(topics.containsKey).toSet();
    final active = available.length > 1 && available.contains(topic)
        ? topic
        : null;
    final scoped = active == null
        ? visible
        : visible.where((e) => category(e) == active).toList();
    final posts = scoped.where(_Filter.posts.matches).length;
    final items = scoped.where(selected.matches).toList()
      ..sort((a, b) {
        // A response shows how someone engages with other people. In the
        // combined view present replies before stand-alone posts.
        if (a.parent == null && b.parent != null) return 1;
        if (b.parent == null && a.parent != null) return -1;
        final time = b.created.compareTo(a.created);
        return time == 0 ? a.id.compareTo(b.id) : time;
      });
    final c = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final wide =
            box.maxWidth >= 880 &&
            MediaQuery.textScalerOf(context).scale(16) <= 21;
        final profile = Material(
          color: c.surface,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(wide ? 22 : 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(author),
              if (encountersFor(board, author.id).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(15, 0, 15, 6),
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('author-encounters'),
                    onPressed: () => showEncounters(
                      context,
                      memberId: author.id,
                      fromProfile: true,
                      fromDiscovery: gate.fromDiscovery,
                    ),
                    icon: const Icon(Icons.forum_outlined, size: 19),
                    label: Text(
                      context.tr('شوف ردوده في سياقها'),
                      textAlign: TextAlign.center,
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                  ),
                ),
              if (available.length > 1)
                _Topics(
                  available,
                  active,
                  (value) => setState(() => topic = value),
                ),
            ],
          ),
        );
        final timeline = Material(
          color: c.surface,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(wide ? 22 : 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Selection(
                current: selected,
                counts: {
                  _Filter.all: scoped.length,
                  _Filter.posts: posts,
                  _Filter.replies: scoped.length - posts,
                },
                choose: (value) => setState(() => selected = value),
              ),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Text(
                        selected == _Filter.posts
                            ? tr('مفيش منشورات متاحة دلوقتي.')
                            : tr('مفيش ردود متاحة دلوقتي.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: c.onSurfaceVariant),
                      ),
                      TextButton(
                        key: const ValueKey('author-reset-kind'),
                        onPressed: () => setState(() => selected = _Filter.all),
                        child: Text(tr('اعرض الكل')),
                      ),
                    ],
                  ),
                ),
              for (final (i, entry) in items.indexed)
                _Excerpt(
                  entry: entry,
                  avatar: author.avatar,
                  parent: board.entries[entry.parent],
                  first: i == 0,
                  last: i == items.length - 1,
                  open: () => _open(entry),
                ),
            ],
          ),
        );
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 1070 : 690),
            child: SingleChildScrollView(
              key: const ValueKey('author-timeline'),
              padding: EdgeInsets.fromLTRB(
                wide ? 20 : 0,
                wide ? 20 : 0,
                wide ? 20 : 0,
                32,
              ),
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 4, child: profile),
                        const SizedBox(width: 18),
                        Expanded(flex: 7, child: timeline),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [profile, timeline],
                    ),
            ),
          ),
        );
      },
    );
  }
}
