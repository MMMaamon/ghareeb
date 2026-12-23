import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../community/state.dart';
import '../l10n/messages.dart';
import '../navigation/page_actions.dart';
import 'cafe_activity.dart';
import 'cafe_index_tiles.dart';
import 'cafe_session.dart';

Future<CafeLocation?> openCafeIndex(
  BuildContext context,
  CafeSeat seat,
  ValueChanged<CafeKey> onDiscard,
) {
  FocusScope.of(context).unfocus();
  return showPageSheet<CafeLocation>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 680),
    showDragHandle: false,
    builder: (_) => _Index(seat: seat, onDiscard: onDiscard),
  );
}

class _Index extends ConsumerStatefulWidget {
  const _Index({required this.seat, required this.onDiscard});
  final CafeSeat seat;
  final ValueChanged<CafeKey> onDiscard;

  @override
  ConsumerState<_Index> createState() => _IndexState();
}

class _IndexState extends ConsumerState<_Index> {
  final _search = TextEditingController();
  final _list = ScrollController();
  CafeSection _section = CafeSection.all;

  @override
  void dispose() {
    _search.dispose();
    _list.dispose();
    super.dispose();
  }

  void _filter(CafeSection section) {
    if (_list.hasClients) _list.jumpTo(0);
    setState(() => _section = section);
  }

  void _open(CafeLocation location) {
    FocusScope.of(context).unfocus();
    closePage(context, location);
  }

  Future<void> _discard(CafeKey key) async {
    final confirmed = await showPageDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr('تمسح المسوّدة؟')),
        scrollable: true,
        content: Text(
          tr('هتتمسح المسوّدة دي بس. أي مشاركة ضفتها هتفضل زي ما هي.'),
        ),
        actions: [
          TextButton(
            onPressed: () => closePage(dialog, false),
            child: Text(tr('احتفظ بيها')),
          ),
          TextButton(
            key: const ValueKey('coffee-discard-yes'),
            onPressed: () => closePage(dialog, true),
            child: Text(
              tr('امسح المسوّدة'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted && canOpenPage(context)) {
      widget.onDiscard(key);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(cafeSession(widget.seat));
    final board = ref.watch(communityProvider).asData?.value;
    final c = Theme.of(context).colorScheme;
    final media = MediaQuery.of(context);
    if (board == null ||
        session.revoked ||
        !widget.seat.accepts(ref.watch(repositoryProvider), board)) {
      return SafeArea(
        child: ListTile(
          title: Text(context.tr('انتهت القعدة.')),
          trailing: IconButton(
            tooltip: context.tr('إغلاق'),
            icon: const Icon(Icons.close),
            onPressed: () => closePage(context),
          ),
        ),
      );
    }

    final drafts = ref.read(cafeSession(widget.seat).notifier).pending;
    final activity = CafeActivity(session, drafts, board.members);
    final found = activity.find(_section, _search.text);
    final large = media.textScaler.scale(14) > 18;
    final keyboard = media.viewInsets.bottom;
    final room = (media.size.height - keyboard).clamp(0.0, 900.0);
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SizedBox(
        height: room * .92,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 10, 18, 6),
                child: Row(
                  children: [
                    const Icon(Icons.local_cafe_rounded, size: 21),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr('قعدتي'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    if (!large)
                      Text(
                        context.tr('لحد ما تخرج بس'),
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    IconButton(
                      key: const ValueKey('coffee-index-close'),
                      tooltip: context.tr('إغلاق قعدتي'),
                      onPressed: () => closePage(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _list,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (keyboard == 0 || room >= 640) ...[
                        CafeProgress(
                          activity: activity,
                          surprise: () {
                            final choice = activity.surprise(session.topic.id);
                            if (choice != null) _open(choice);
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextField(
                        key: const ValueKey('coffee-index-search'),
                        controller: _search,
                        enableIMEPersonalizedLearning: false,
                        enableSuggestions: false,
                        autocorrect: false,
                        textInputAction: TextInputAction.search,
                        maxLength: 100,
                        onChanged: (_) => _filter(_section),
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: large
                              ? context.tr('بحث')
                              : context.tr('ابحث في قعدتك'),
                          hintMaxLines: 1,
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: context.tr('مسح البحث'),
                                  icon: const Icon(Icons.cancel_outlined),
                                  onPressed: () {
                                    _search.clear();
                                    _filter(_section);
                                  },
                                ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      CafeSections(
                        activity: activity,
                        selected: _section,
                        onChanged: _filter,
                      ),
                      const SizedBox(height: 12),
                      if (found.isEmpty)
                        _Empty(
                          section: _section,
                          searching: _search.text.trim().isNotEmpty,
                        ),
                      for (final row in found)
                        CafeIndexTile(
                          row: row,
                          current: row.topic.id == session.topic.id,
                          answered: activity.answered.contains(row.topic.id),
                          draft: activity.unfinished.contains(row.topic.id),
                          onTap: () => _open(row.location),
                          onDiscard: () => _discard(row.key),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.section, required this.searching});
  final CafeSection section;
  final bool searching;
  @override
  Widget build(BuildContext context) {
    final message = searching
        ? context.tr('مفيش نتيجة هنا. جرّب كلمة تانية أو اختار قسم تاني.')
        : switch (section) {
            CafeSection.drafts => context.tr(
              'ابدأ تكتب أي ردّ وسيبه قبل ما تضيفه. هتلاقيه هنا طول القعدة.',
            ),
            CafeSection.sent => context.tr(
              'إجاباتك وردودك هتظهر هنا أول ما تضيفها.',
            ),
            CafeSection.likes => context.tr(
              'اضغط على القلب جنب أي مشاركة عشان ترجع لها هنا.',
            ),
            CafeSection.all => context.tr('مفيش أسئلة متاحة.'),
          };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 26),
      child: Column(
        children: [
          Icon(
            searching ? Icons.search_off_rounded : Icons.local_cafe_outlined,
            size: 34,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
