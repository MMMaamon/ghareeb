import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/author.dart';
import '../community/entry_card.dart';
import '../community/state.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import '../scenarios/catalog.dart';
import '../styles/brand.dart';
import 'impact.dart';
import '../identity/expression.dart';
import 'impact_picker.dart';

part 'history_card.dart';

typedef _Item = ({
  ContentRef target,
  Member author,
  String caption,
  String text,
  bool canViewAuthor,
});

/// Derive this page from visible content only. Never store a copy of a post,
/// a private note or the previous day's choices in the route or preferences.
List<_Item> _items(Community board, ImpactKind? filter) {
  bool selected(ContentRef target) {
    final kind = board.myImpacts[target.key];
    return kind != null && (filter == null || kind == filter);
  }

  final rows = <_Item>[];
  final day = board.scenario;
  if (day != null &&
      day.mine != null &&
      day.dayId == dayIdFor(DateTime.now())) {
    for (final answer in day.others) {
      final target = ContentRef.scenario(answer.id);
      final author = board.members[answer.authorId];
      final prompt = day.scenario;
      if (author == null ||
          author.id == board.me?.id ||
          !selected(target) ||
          (answer.scenarioId != null && answer.scenarioId != prompt.id)) {
        continue;
      }
      rows.add((
        target: target,
        author: author,
        caption: tr('موقف اليوم · {0}', [prompt.title]),
        text: prompt.options[answer.optionId]!,
        canViewAuthor: board.entries.values.any(
          (post) => post.authorId == author.id,
        ),
      ));
    }
  }

  // myImpacts carries no send timestamps. Sort by publication date instead.
  final contributions = <Entry>[];
  ContentRef targetOf(Entry item) => item.parent == null
      ? ContentRef.post(item.id)
      : ContentRef.reply(item.id);
  for (final item in board.entries.values) {
    if (item.authorId != board.me?.id && selected(targetOf(item))) {
      contributions.add(item);
    }
  }
  contributions.sort((a, b) => b.created.compareTo(a.created));
  for (final entry in contributions) {
    final author = board.members[entry.authorId];
    if (author == null) continue;
    rows.add((
      target: targetOf(entry),
      author: author,
      caption:
          '${entry.parent == null ? tr('منشور') : tr('ردّ')} · ${elapsed(entry.created)}',
      text: entry.body,
      canViewAuthor: true,
    ));
  }
  return rows;
}

class ImpactHistoryButton extends ConsumerWidget {
  const ImpactHistoryButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(repositoryProvider);
    final owner = ref.watch(communityProvider).asData?.value.me?.id;
    if (!repository.demo || owner == null) return const SizedBox.shrink();
    return OutlinedButton.icon(
      key: const ValueKey('impact-history-open'),
      icon: const Icon(Icons.favorite_border_rounded, size: 21),
      label: Text(context.tr('كلام أثّر فيّ')),
      onPressed: () => pushPage<void>(
        context,
        (_) => _History(owner, repository),
        private: true,
      ),
    );
  }
}

class _History extends ConsumerStatefulWidget {
  const _History(this.owner, this.repository);
  final String owner;
  final CommunityRepository repository;

  @override
  ConsumerState<_History> createState() => _HistoryState();
}

class _HistoryState extends ConsumerState<_History> {
  ImpactKind? filter;
  bool ended = false;

  void _check() {
    final data = ref.read(communityProvider);
    final repo = ref.read(repositoryProvider);
    if (data.isLoading ||
        data.asData?.value.me?.id != widget.owner ||
        !identical(repo, widget.repository) ||
        !repo.demo) {
      ended = true;
    }
  }

  void _open(_Item item, {required bool author}) {
    _check();
    if (ended) return;
    final current = ref.read(communityProvider).asData!.value;
    final target = item.target;
    final visible = _items(
      current,
      filter,
    ).any((row) => row.target == target && row.author.id == item.author.id);
    if (!visible) return;
    if (author) {
      showAuthor(context, item.author.id);
      return;
    }
    final entry = current.entries[target.id];
    if (entry == null ||
        entry.authorId != item.author.id ||
        (entry.parent == null) != (target.type == ContentType.post)) {
      return;
    }
    ThreadPage.openEntry(context, entry);
  }

  Future<void> _choose() async {
    final choice = await showPageSheet<({ImpactKind? kind})>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 480),
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final kind in <ImpactKind?>[null, ...ImpactKind.values])
                ListTile(
                  key: ValueKey('impact-history-kind-${kind?.name ?? "all"}'),
                  leading: kind == null
                      ? const Icon(Icons.view_agenda_outlined)
                      : ExpressionFace(kind.expression, size: 33),
                  title: Text(kind?.label ?? tr('كل التقديرات')),
                  selected: filter == kind,
                  trailing: filter == kind
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => closePage(ctx, (kind: kind)),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || ended || choice == null) return;
    setState(() => filter = choice.kind);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(communityProvider, (_, _) => _check());
    ref.listen(repositoryProvider, (_, _) => _check());
    final board = ref.watch(communityProvider).asData?.value;
    ref.watch(repositoryProvider);
    _check();
    final c = Theme.of(context).colorScheme;
    final rows = ended || board == null
        ? const <_Item>[]
        : _items(board, filter);
    final hasFilter = filter != null;
    return Scaffold(
      key: const ValueKey('impact-history-page'),
      appBar: AppBar(
        leading: const BackButton(key: ValueKey('impact-history-back')),
        title: Text(context.tr('كلام أثّر فيّ')),
      ),
      body: ended
          ? Center(child: Text(context.tr('انتهت الجلسة.')))
          : SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 660),
                  child: ListView.builder(
                    key: ValueKey(filter),
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
                    itemCount: rows.length + 1,
                    itemBuilder: (context, i) {
                      if (i > 0) {
                        final item = rows[i - 1];
                        return _HistoryCard(
                          item,
                          onAuthor: item.canViewAuthor
                              ? () => _open(item, author: true)
                              : null,
                          onThread: item.target.type == ContentType.scenario
                              ? null
                              : () => _open(item, author: false),
                        );
                      }
                      if (rows.isEmpty && !hasFilter) {
                        return Paper(
                          key: const ValueKey('impact-history-empty'),
                          child: Column(
                            spacing: 12,
                            children: [
                              Icon(
                                Icons.favorite_border_rounded,
                                size: 38,
                                color: c.primary,
                              ),
                              Text(
                                context.tr('إيه الكلام اللي لمسك؟'),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                context.tr(
                                  'اضغط «أثّر فيّ» تحت منشور أو ردّ واختار إحساسك. هتلاقي هنا الكلام اللي لسه متاح ليك.',
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.tr(
                              'تقديراتك على الكلام المتاح ليك. اضغط على إحساسك عشان تغيّره أو تلغيه.',
                            ),
                            style: TextStyle(color: c.onSurfaceVariant),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              TextButton.icon(
                                key: const ValueKey('impact-history-filter'),
                                onPressed: _choose,
                                icon: const Icon(
                                  Icons.filter_list_rounded,
                                  size: 20,
                                ),
                                label: Text(
                                  filter?.label ?? context.tr('كل التقديرات'),
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.lock_outline_rounded,
                                    size: 16,
                                    color: c.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    context.tr('خاص بيك'),
                                    style: TextStyle(
                                      color: c.onSurfaceVariant,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          if (rows.isEmpty)
                            Paper(
                              child: Column(
                                children: [
                                  Text(
                                    context.tr(
                                      'مفيش كلام متاح بالتقدير ده دلوقتي.',
                                    ),
                                  ),
                                  TextButton(
                                    key: const ValueKey('impact-history-reset'),
                                    onPressed: () =>
                                        setState(() => filter = null),
                                    child: Text(context.tr('اعرض الكل')),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
    );
  }
}
