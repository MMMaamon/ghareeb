part of 'network.dart';

/// Keep the local entry points within a single row, with the longer preview
/// reserved for screens where it fits alongside the gesture and label.
class _HomeConversations extends StatelessWidget {
  const _HomeConversations(this.state, this.hidden);
  final LiveState state;
  final bool hidden;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final care = _careIndex(state.board!);
    final question = care.all
        .where((r) => r.source.authorId == state.me!.id && r.update == null)
        .firstOrNull;
    final item = question?.question ?? care.all.firstOrNull?.latest;
    return LayoutBuilder(
      builder: (context, box) {
        final size = MediaQuery.textScalerOf(context).scale(16);
        final full = box.maxWidth >= 620 && size < 19;
        final dense =
            box.maxWidth >= 344 &&
            box.maxWidth < 516 &&
            size <= 16 &&
            Localizations.localeOf(context).languageCode == 'ar';
        final stacked = !dense && !full && (box.maxWidth < 516 || size > 18);
        Widget tile(
          String id,
          Color accent,
          Widget art,
          String title,
          String detail,
          VoidCallback action,
        ) {
          final image = SizedBox(
            width: full
                ? 54
                : dense
                ? 29
                : 40,
            height: full
                ? 46
                : dense
                ? 26
                : 32,
            child: art,
          );
          final name = Text(
            title,
            textAlign: stacked ? TextAlign.center : TextAlign.start,
            style: TextStyle(
              fontSize: dense ? 14 : 16,
              fontWeight: FontWeight.bold,
              height: 1.45,
              color: accent,
            ),
          );
          return Expanded(
            child: Material(
              color: Color.alphaBlend(
                accent.withValues(alpha: .075),
                c.surface,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: accent.withValues(alpha: .16)),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey(id),
                onTap: action,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: full
                        ? 12
                        : dense
                        ? 3
                        : 8,
                    vertical: stacked ? 6 : 10,
                  ),
                  child: stacked
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [image, name],
                        )
                      : Row(
                          children: [
                            image,
                            SizedBox(width: dense ? 3 : 7),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  name,
                                  if (full)
                                    Text(
                                      detail,
                                      textDirection: contentDirection(
                                        detail,
                                        null,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        height: 1.55,
                                        color: c.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          );
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tile(
                'voice-home',
                c.tertiary,
                const CharacterScene.invite(),
                context.tr('هتقول إيه؟'),
                context.tr('كل واحد قالها بطريقته'),
                () => pushPage<void>(
                  context,
                  (_) => _VoiceHub(hidden: hidden),
                  private: true,
                ),
              ),
              const SizedBox(width: 8),
              tile(
                'heard-home',
                _heardInk(context),
                const CharacterScene.listen(),
                context.tr('من ردّ لردّ'),
                context.tr('ردّك وصل إزاي؟'),
                () => _openHeardHub(context, hidden),
              ),
              const SizedBox(width: 8),
              tile(
                'care-home',
                c.primary,
                const CharacterScene.repair(),
                CheckIn.ask.label,
                item?.body ??
                    context.tr('اسأل صاحب الموقف إيه اللي حصل بعدها.'),
                () => _careHub(
                  context,
                  hidden,
                  scope: question == null
                      ? _CareScope.all
                      : _CareScope.received,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

enum _VoiceScope { all, mine, open }

class _VoiceHub extends ConsumerStatefulWidget {
  const _VoiceHub({required this.hidden});
  final bool hidden;
  @override
  ConsumerState<_VoiceHub> createState() => _VoiceHubState();
}

class _VoiceHubState extends ConsumerState<_VoiceHub> {
  _VoiceScope scope = _VoiceScope.all;
  late final owner = ref.read(liveProvider).me?.id;
  @override
  Widget build(BuildContext context) {
    final board = ref.watch(liveProvider.select((s) => s.board));
    if (board == null ||
        owner == null ||
        board.me?.id != owner ||
        !_community72(ref)) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final index = _voiceIndex(board);
    final groups = index.groups.values
        .where(
          (g) => switch (scope) {
            _VoiceScope.all => true,
            _VoiceScope.mine => g.authors.contains(owner),
            _VoiceScope.open => _canVoice(board, g.source),
          },
        )
        .toList();
    // An upgraded tab may contain no voice replies yet. Use real visible
    // threads from that tab, without merging fixtures into a saved world.
    final fresh =
        scope == _VoiceScope.open ||
            (scope == _VoiceScope.all && groups.isEmpty)
        ? board.threads
              .where(
                (e) => !index.groups.containsKey(e.id) && _canVoice(board, e),
              )
              .take(4)
              .toList()
        : const <Entry>[];
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      key: const ValueKey('voice-hub'),
      appBar: AppBar(title: Text(context.tr('هتقول إيه؟'))),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 724),
            child: ListView.builder(
              key: ValueKey(scope),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 38),
              itemCount: 1 + groups.length + fresh.length,
              itemBuilder: (ctx, i) {
                if (i == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const SizedBox(
                            width: 68,
                            height: 54,
                            child: CharacterScene.invite(),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.tr(
                                'كل ردّ بيحكي صاحبه كان هيقول إيه، وليه.',
                              ),
                              style: TextStyle(
                                fontSize: 16,
                                height: 1.55,
                                fontWeight: FontWeight.w600,
                                color: c.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final tab in _VoiceScope.values)
                            ChoiceChip(
                              key: ValueKey('voice-scope-${tab.name}'),
                              selected: scope == tab,
                              onSelected: (_) => setState(() => scope = tab),
                              label: Text(switch (tab) {
                                _VoiceScope.all => context.tr('الكل'),
                                _VoiceScope.mine => context.tr(
                                  'مواقف شاركت فيها',
                                ),
                                _VoiceScope.open => context.tr(
                                  'مواقف لسه هردّ عليها',
                                ),
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (groups.isEmpty && fresh.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text(
                            context.tr('لسه مفيش ردود من النوع ده.'),
                            style: const TextStyle(fontSize: 16, height: 1.6),
                          ),
                        ),
                    ],
                  );
                }
                if (i > groups.length) {
                  final entry = fresh[i - 1 - groups.length];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _SituationCard(
                      source: entry,
                      opening: true,
                      onTap: () async {
                        await _writeVoice(context, entry);
                        if (!mounted || scope != _VoiceScope.open) return;
                        final current = ref.read(liveProvider).board;
                        if (current?.me?.id == owner &&
                            current != null &&
                            (_voiceIndex(
                                  current,
                                ).groups[entry.id]?.authors.contains(owner) ??
                                false)) {
                          setState(() => scope = _VoiceScope.mine);
                        }
                      },
                    ),
                  );
                }
                final group = groups[i - 1];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _SituationCard(
                    source: group.source,
                    opening: true,
                    count: group.replies.length,
                    onTap: () => _openVoice(context, group, widget.hidden),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _SituationCard extends StatelessWidget {
  const _SituationCard({
    required this.source,
    required this.opening,
    required this.onTap,
    this.count = 0,
  });
  final Entry source;
  final bool opening;
  final VoidCallback onTap;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final topic = topics[source.topic];
    final heading = source.parent == null
        ? context.tr('الموقف من منشور')
        : context.tr('الموقف من ردّ');
    final amount = MaterialLocalizations.of(context).formatDecimal(count);
    return Paper(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey(
            !opening
                ? 'voice-source-open'
                : count == 0
                ? 'voice-start-${source.id}'
                : 'voice-open-${source.id}',
          ),
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 9,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (topic != null)
                      Text(
                        topic.label,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: topicInk(context, topic),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    Text(
                      heading,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: c.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  source.body,
                  maxLines: opening ? 4 : null,
                  overflow: opening ? TextOverflow.ellipsis : null,
                  textDirection: contentDirection(source.body, null),
                  style: TextStyle(
                    color: c.onSurface,
                    fontSize: opening ? 17 : 18,
                    fontWeight: FontWeight.w600,
                    height: 1.7,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (opening && count > 0) ...[
                      const SizedBox(
                        width: 44,
                        height: 34,
                        child: CharacterScene.listen(),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${context.tr('الردود')} · $amount',
                          style: TextStyle(
                            fontSize: 14,
                            color: c.onSurfaceVariant,
                            height: 1.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        opening
                            ? count == 0
                                  ? context.tr('جرّب تردّ بطريقتك')
                                  : context.tr('افتح الموقف')
                            : context.tr('شوف الموقف كامل'),
                        textAlign: opening && count > 0
                            ? TextAlign.end
                            : TextAlign.start,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: c.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileVoices extends ConsumerWidget {
  const _ProfileVoices({required this.person, required this.hidden});
  final String person;
  final bool hidden;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = ref.watch(liveProvider.select((s) => s.board));
    if (b == null ||
        !_voiceIndex(b).groups.values.any((g) => g.authors.contains(person))) {
      return const SizedBox.shrink();
    }
    final title = person == b.me?.id
        ? context.tr('ردودي في المواقف')
        : context.tr('ردوده في المواقف');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OutlinedButton.icon(
        key: ValueKey('voice-profile-$person'),
        onPressed: () => pushPage<void>(
          context,
          (_) => _VoiceHistory(person: person, hidden: hidden),
          private: true,
        ),
        icon: const SizedBox(
          width: 38,
          height: 30,
          child: CharacterScene.invite(),
        ),
        label: Text(title),
      ),
    );
  }
}

class _VoiceHistory extends ConsumerWidget {
  const _VoiceHistory({required this.person, required this.hidden});
  final String person;
  final bool hidden;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = ref.watch(liveProvider.select((s) => s.board));
    final rows = b == null || !_community72(ref)
        ? const <Encounter>[]
        : [
            for (final e in _recentIndex(b).values)
              if (e.response.authorId == person &&
                  _voiceIndex(b).byReply.containsKey(e.response.id))
                e,
          ];
    return Scaffold(
      key: const ValueKey('voice-profile-page'),
      appBar: AppBar(
        title: Text(
          person == b?.me?.id
              ? context.tr('ردودي في المواقف')
              : context.tr('ردوده في المواقف'),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: rows.isEmpty
                ? Center(child: Text(context.tr('لسه مفيش ردود من النوع ده.')))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(13, 14, 13, 38),
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final row = rows[i];
                      return _RecentCard(
                        key: ValueKey('voice-profile-row-${row.response.id}'),
                        source: row.prompt,
                        reply: row.response,
                        hidden: hidden,
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}
