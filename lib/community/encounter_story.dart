part of 'encounter_reader.dart';

class _ReadingGuide extends StatelessWidget {
  const _ReadingGuide({
    required this.self,
    required this.source,
    required this.choice,
    required this.compare,
    required this.index,
    required this.total,
  });
  final bool self;
  final String? source, choice;
  final VoidCallback? compare;
  final int index, total;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final number = MaterialLocalizations.of(context).formatDecimal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 4,
          children: [
            Semantics(
              liveRegion: true,
              header: true,
              child: Text(
                context.tr('الموقف {0} من {1}', [
                  number(index + 1),
                  number(total),
                ]),
                key: const ValueKey('encounter-position'),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                  color: c.primary,
                  height: 1.5,
                ),
              ),
            ),
            if (compare != null)
              TextButton.icon(
                key: const ValueKey('encounter-compare'),
                onPressed: compare,
                icon: const Icon(Icons.compare_arrows_rounded, size: 21),
                label: Text(context.tr('قارن الردود')),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  backgroundColor: c.surface,
                  side: BorderSide(color: c.outlineVariant),
                ),
              )
            else if (!self)
              Text(
                source == null
                    ? context.tr('أمثلة من نقاشات التجربة')
                    : context.tr('صاحب الإجابة في «{0}»', [source!]),
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.7,
                  color: c.onSurfaceVariant,
                ),
              ),
          ],
        ),
        if (choice != null) ...[
          const SizedBox(height: 5),
          Text(
            '«$choice»',
            key: const ValueKey('encounter-choice'),
            style: TextStyle(
              fontSize: 16,
              height: 1.6,
              fontWeight: FontWeight.w600,
              color: c.onSurface,
            ),
          ),
        ],
        if (total > 1) ...[
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (index + 1) / total,
              minHeight: 4,
              backgroundColor: c.surfaceContainerHighest,
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          self
              ? context.tr(
                  'ردودك على الناس في النقاشات المتاحة. دي معاينة ليك بس.',
                )
              : context.tr(
                  'كل الردود هنا لنفس الشخص، واللقب مخفي لحد ما تختار تشوفه.',
                ),
          style: TextStyle(
            fontSize: 14,
            height: 1.6,
            color: c.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Story extends StatelessWidget {
  const _Story({
    super.key,
    required this.encounter,
    required this.respond,
    required this.tail,
    required this.confirmation,
    required this.self,
    required this.inspect,
    required this.wide,
  });
  final Encounter encounter;
  final List<Entry> tail;
  final String? confirmation;
  final VoidCallback? respond;
  final bool self, wide;
  final VoidCallback inspect;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final topic = topics[encounter.root.topic]!;
    final prompt = encounter.prompt;
    final response = encounter.response;
    final lead = _ContextCard(
      key: const ValueKey('encounter-context'),
      entry: prompt,
      icon: topic.icon,
      title: encounter.replyTo == null
          ? context.tr('سياق النقاش')
          : context.tr('التعليق الأصلي'),
      meta: topic.label,
      intent: encounter.replyTo == null ? encounter.root.intent?.label : null,
    );
    final message = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: c.primaryContainer,
          borderRadius: const BorderRadius.all(Radius.circular(21)),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.subdirectory_arrow_left_rounded,
                      size: 21,
                      color: c.onPrimaryContainer,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        self ? context.tr('ردّك') : context.tr('الردّ'),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: c.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ReadingBody(
                  entry: response,
                  compact: true,
                  builder: (value, _) => Text(
                    value,
                    key: const ValueKey('encounter-response'),
                    style: TextStyle(
                      fontSize: wide ? 21 : 18,
                      height: 1.75,
                      fontWeight: FontWeight.bold,
                      color: c.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (!self)
                      ImpactPicker(
                        target: ContentRef.reply(response.id),
                        compact: true,
                      ),
                    if (self)
                      WithdrawEntryButton(entry: response)
                    else
                      TextButton.icon(
                        key: const ValueKey('encounter-reply'),
                        icon: const Icon(Icons.reply_rounded, size: 19),
                        onPressed: respond,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          foregroundColor: c.onPrimaryContainer,
                        ),
                        label: Text(context.tr('ردّ')),
                      ),
                    TextButton.icon(
                      key: const ValueKey('encounter-thread'),
                      onPressed: inspect,
                      icon: const Icon(Icons.open_in_new_rounded, size: 17),
                      label: Text(context.tr('افتح الردّ في النقاش')),
                      style: TextButton.styleFrom(
                        foregroundColor: c.onPrimaryContainer,
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                      ),
                    ),
                  ],
                ),
                if (confirmation case final sent?)
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_outline_rounded,
                            size: 19,
                            color: c.onPrimaryContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              sent,
                              key: const ValueKey('encounter-sent'),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: c.onPrimaryContainer,
                                height: 1.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (!self)
                  Text(
                    context.tr('اللقب هيظهر جوّه النقاش'),
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: c.onPrimaryContainer,
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (encounter.followUp case final follow?) ...[
          const SizedBox(height: 12),
          _ContextCard(
            key: const ValueKey('encounter-followup'),
            entry: follow,
            icon: Icons.forum_outlined,
            title: context.tr('تعقيب من الطرف التاني'),
          ),
        ],
        if (tail.isNotEmpty)
          _MoreTurns(turns: tail, writer: response.authorId, self: self),
      ],
    );
    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: lead),
          const SizedBox(width: 20),
          Expanded(child: message),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [lead, const SizedBox(height: 12), message],
    );
  }
}

class _ContextCard extends StatefulWidget {
  const _ContextCard({
    super.key,
    required this.entry,
    required this.title,
    required this.icon,
    this.meta,
    this.intent,
  });
  final Entry entry;
  final String title;
  final String? meta, intent;
  final IconData icon;
  @override
  State<_ContextCard> createState() => _ContextCardState();
}

class _ContextCardState extends State<_ContextCard> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 9,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(widget.icon, size: 19, color: c.primary),
                Text(
                  widget.title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: c.primary,
                    height: 1.55,
                  ),
                ),
                if (widget.meta case final meta?)
                  Text(
                    meta,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.6,
                      color: c.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            if (widget.intent case final intent?)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Text(
                  intent,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: c.onSurfaceVariant,
                  ),
                ),
              ),
            const SizedBox(height: 9),
            ReadingBody(
              entry: widget.entry,
              compact: true,
              builder: (value, _) {
                final long = value.characters.length > 240;
                final display = long && !expanded
                    ? '${value.characters.take(220)}…'
                    : value;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      display,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.65,
                        color: c.onSurface,
                      ),
                    ),
                    if (long)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          onPressed: () => setState(() => expanded = !expanded),
                          child: Text(
                            expanded
                                ? context.tr('اختصر الموقف')
                                : context.tr('كمّل قراءة الموقف'),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StoryActions extends StatelessWidget {
  const _StoryActions({
    required this.previous,
    required this.next,
    required this.reveal,
    required this.another,
    required this.showNavigation,
  });
  final VoidCallback? previous, next, reveal, another;
  final bool showNavigation;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 960;
    final large =
        MediaQuery.textScalerOf(context).scale(15) > 19 ||
        MediaQuery.sizeOf(context).width < 355;
    final navigation = Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (next != null)
          FilledButton.icon(
            key: const ValueKey('encounter-next'),
            icon: const Icon(Icons.arrow_forward_rounded, size: 20),
            iconAlignment: IconAlignment.end,
            onPressed: next,
            label: Text(context.tr('الموقف التالي')),
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
          ),
        if (previous != null)
          OutlinedButton.icon(
            key: const ValueKey('encounter-previous'),
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            onPressed: previous,
            label: Text(context.tr('الموقف السابق')),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
      ],
    );
    final secondary = Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 10,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (reveal != null)
          TextButton.icon(
            key: const ValueKey('encounter-reveal'),
            icon: const Icon(Icons.person_outline_rounded, size: 19),
            label: Text(context.tr('اعرض اللقب والمشاركات')),
            onPressed: reveal,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 5),
            ),
          ),
        if (another != null)
          TextButton.icon(
            key: const ValueKey('encounter-switch'),
            icon: const Icon(Icons.swap_horiz_rounded, size: 21),
            label: Text(context.tr('شخص تاني')),
            onPressed: another,
            style: TextButton.styleFrom(
              foregroundColor: c.onSurfaceVariant,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 5),
            ),
          ),
      ],
    );
    if (wide && !large) {
      return Row(
        children: [
          if (showNavigation) Expanded(child: navigation),
          Expanded(child: secondary),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showNavigation) navigation,
        if (reveal != null || another != null) ...[
          if (showNavigation) const SizedBox(height: 14),
          const Divider(),
          secondary,
        ],
      ],
    );
  }
}

/// Keep only the number of visible turns. Every rebuild uses the live chain.
class _MoreTurns extends StatefulWidget {
  const _MoreTurns({
    required this.turns,
    required this.writer,
    required this.self,
  });
  final List<Entry> turns;
  final String writer;
  final bool self;
  @override
  State<_MoreTurns> createState() => _MoreTurnsState();
}

class _MoreTurnsState extends State<_MoreTurns> {
  int limit = 0;
  @override
  void didUpdateWidget(_MoreTurns oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (var i = 0; i < limit; i++) {
      if (i >= widget.turns.length ||
          oldWidget.turns[i].id != widget.turns[i].id) {
        limit = 0;
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final complete = limit >= widget.turns.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final turn in widget.turns.take(limit)) ...[
          const SizedBox(height: 12),
          _ContextCard(
            key: ValueKey('encounter-turn-${turn.id}'),
            entry: turn,
            icon: turn.authorId == widget.writer
                ? Icons.reply_rounded
                : Icons.forum_outlined,
            title: turn.authorId == widget.writer
                ? (widget.self
                      ? context.tr('ردّك')
                      : context.tr('ردّ نفس الشخص'))
                : context.tr('تعقيب من الطرف التاني'),
          ),
        ],
        const SizedBox(height: 6),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const ValueKey('encounter-continue'),
            onPressed: () => setState(
              () => limit = complete
                  ? 0
                  : (limit + 2).clamp(0, widget.turns.length),
            ),
            icon: Icon(
              complete ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            ),
            label: Text(
              complete ? context.tr('اختصر الموقف') : context.tr('كمّل الحوار'),
            ),
          ),
        ),
      ],
    );
  }
}
