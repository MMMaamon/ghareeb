part of 'network.dart';

String _lensLabel74(BuildContext context, Lens74 lens) => switch (lens) {
  Lens74.any => context.tr('كل الردود'),
  Lens74.differentPeople => context.tr('مع ناس مختلفة'),
  Lens74.disagreement => context.tr('وقت الاختلاف'),
  Lens74.question => context.tr('سؤال واهتمام'),
  Lens74.support => context.tr('معاك'),
  Lens74.reconsider => context.tr('تغيير الرأي'),
};

class _EvidenceDeck74 extends ConsumerStatefulWidget {
  const _EvidenceDeck74({required this.viewer, required this.hidden});
  final String viewer;
  final bool hidden;
  @override
  ConsumerState<_EvidenceDeck74> createState() => _EvidenceDeckState74();
}

class _EvidenceDeckState74 extends ConsumerState<_EvidenceDeck74>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  Lens74 lens = Lens74.any;
  String? second, reason;
  final history = <String>[];

  void clearView() {
    second = null;
    reason = null;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final state = ref.watch(liveProvider);
    final b = state.board;
    if (b == null || state.me?.id != widget.viewer || !_community72(ref)) {
      return const SizedBox.shrink();
    }
    final skipped = ref.watch(_discoveryDismissals67);
    final circle = _circleIndex(b);
    final topics = (state.daily67['topics'] as List? ?? const [])
        .whereType<String>()
        .toSet();
    final rows = recommendations74(
      b,
      circle,
      topics,
      lens: lens,
      skip: skipped,
    );
    final pair = rows.firstOrNull;
    final undo =
        history.reversed.where(skipped.contains).firstOrNull ??
        skipped.lastOrNull;
    final c = Theme.of(context).colorScheme;
    final accent = c.brightness == Brightness.dark
        ? const Color(0xff8bdfcd)
        : const Color(0xff136353);
    final person = pair?.person;
    final shown =
        pair != null && second == pair.second?.reply.id && pair.second != null
        ? pair.second
        : pair?.first;
    final tag = shown?.reply.id;
    final name = widget.hidden
        ? context.tr('ردّه')
        : b.members[person]?.name ?? context.tr('ردّه');

    Widget passage(Entry entry, String label, {bool main = false}) {
      final action = main ? _portraitAction71(entry) : null;
      return Material(
        color: main ? accent.withValues(alpha: .075) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('discover74-turn-${entry.id}'),
          onTap: () => _thread(context, entry.id, hidden: widget.hidden),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: main ? 12 : 4,
              vertical: 9,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 7,
                  runSpacing: 3,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: main ? accent : c.onSurfaceVariant,
                        fontSize: 14,
                        height: 1.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (action != null)
                      Text(
                        _portraitActionTitle71(context, action),
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                if (main ||
                    entry.isVoice ||
                    entry.heard != null ||
                    entry.ground != null ||
                    entry.practice != null)
                  _CircleWords(entry, compact: true)
                else
                  _EntryWords(
                    entry,
                    child: Text(
                      entry.body,
                      textDirection: contentDirection(entry.body, null),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.onSurface,
                        fontSize: 15,
                        height: 1.6,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    void reset() {
      if (undo == null) return;
      ref.read(_discoveryDismissals67.notifier).restore(undo);
      setState(() {
        history.remove(undo);
        clearView();
      });
    }

    final empty = pair == null && lens == Lens74.any && skipped.isEmpty;
    return Padding(
      key: const ValueKey('discovery74'),
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 60,
                height: 46,
                child: CharacterScene.listen(),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  context.tr('من ردوده'),
                  style: TextStyle(
                    color: c.onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                  ),
                ),
              ),
              if (undo != null)
                TextButton(
                  key: const ValueKey('discover74-undo'),
                  onPressed: reset,
                  child: Text(context.tr('تراجع')),
                ),
            ],
          ),
          if (!empty) ...[
            const SizedBox(height: 5),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final item in Lens74.values)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 7),
                      child: ChoiceChip(
                        key: ValueKey('discover74-lens-${item.name}'),
                        selected: lens == item,
                        showCheckmark: false,
                        label: Text(_lensLabel74(context, item)),
                        onSelected: (_) => setState(() {
                          lens = item;
                          clearView();
                        }),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (shown == null || pair == null || person == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
              child: Text(
                empty
                    ? context.tr('هتلاقي هنا ردود على مواقف عامة من غير أسماء.')
                    : context.tr('مفيش ردود مناسبة دلوقتي. جرّب اختيار تاني.'),
                style: TextStyle(height: 1.6, color: c.onSurfaceVariant),
              ),
            )
          else
            Paper(
              key: ValueKey('evidence74-$person'),
              padding: const EdgeInsets.fromLTRB(13, 6, 13, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (pair.second != null)
                        TextButton.icon(
                          key: const ValueKey('discover74-other'),
                          onPressed: () => setState(() {
                            reason = null;
                            second = shown == pair.first
                                ? pair.second!.reply.id
                                : null;
                          }),
                          icon: const Icon(Icons.swap_horiz_rounded, size: 19),
                          label: Text(
                            shown == pair.first
                                ? context.tr('موقف تاني')
                                : context.tr('الرجوع للموقف الأول'),
                          ),
                        ),
                      TextButton(
                        key: const ValueKey('discover74-why'),
                        onPressed: () =>
                            setState(() => reason = reason == tag ? null : tag),
                        child: Text(context.tr('ليه ظهر لي؟')),
                      ),
                    ],
                  ),
                  if (reason == tag)
                    DecoratedBox(
                      key: const ValueKey('discover74-details'),
                      decoration: BoxDecoration(
                        color: c.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(11),
                        child: Text(
                          [
                            if (pair.second != null)
                              context.tr(
                                'ردّ على شخصين مختلفين في نقاشين منفصلين.',
                              ),
                            if (shown.answer != null)
                              context.tr('الطرف التاني رجع وردّ عليه مباشرة.'),
                            if (shown.topic)
                              context.tr('الموقف من المواضيع اللي اخترتها.'),
                            if (shown.shared)
                              context.tr('كتبتوا في نفس النقاش.'),
                            if (pair.second == null &&
                                shown.answer == null &&
                                !shown.topic &&
                                !shown.shared)
                              context.tr('ده ردّ منشور على كلام شخص تاني.'),
                            context.tr(
                              'بنعرض كلامه في سياقه. رسائلك الخاصة وعدد المتابعين مش بيدخلوا في الاختيار.',
                            ),
                          ].join(' '),
                          style: TextStyle(
                            color: c.onSurfaceVariant,
                            fontSize: 14,
                            height: 1.6,
                          ),
                        ),
                      ),
                    ),
                  passage(
                    shown.source,
                    shown.source.authorId == widget.viewer
                        ? context.tr('كلامك')
                        : context.tr('الكلام اللي ردّ عليه'),
                  ),
                  passage(shown.reply, name, main: true),
                  if (shown.answer case final answer?)
                    passage(
                      answer,
                      answer.authorId == widget.viewer
                          ? context.tr('ردّك')
                          : context.tr('ردّ الطرف التاني'),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 4,
                    runSpacing: 5,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton.tonal(
                        key: const ValueKey('discover74-profile'),
                        onPressed: () => _profile(
                          context,
                          person,
                          revealed: !widget.hidden,
                          fromEntry: shown.reply,
                        ),
                        child: Text(context.tr('شوف مواقفه')),
                      ),
                      TextButton(
                        key: const ValueKey('discover74-thread'),
                        onPressed: () => _thread(
                          context,
                          shown.reply.id,
                          hidden: widget.hidden,
                        ),
                        child: Text(context.tr('افتح النقاش')),
                      ),
                      TextButton(
                        key: const ValueKey('discover74-skip'),
                        onPressed: () {
                          ref
                              .read(_discoveryDismissals67.notifier)
                              .hide(person);
                          setState(() {
                            history.add(person);
                            clearView();
                          });
                        },
                        child: Text(context.tr('شخص تاني')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
