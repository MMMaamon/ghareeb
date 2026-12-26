part of 'network.dart';

// A block or withdrawal in a second session can invalidate a cached alert.
Future<LiveState?> _latestCommunity72(
  BuildContext context,
  WidgetRef ref,
  String? viewer,
) async {
  if (!context.mounted ||
      viewer == null ||
      !_readCommunity72(ref) ||
      ref.read(liveProvider).me?.id != viewer) {
    return null;
  }
  final game = ref.read(_playground);
  if (game != null) {
    return game.world.viewer == viewer
        ? LiveState.fromJson(game.world.feed())
        : null;
  }
  if (ref.read(liveProvider).busy) return null;
  await ref.read(liveProvider.notifier).refresh();
  if (!context.mounted) return null;
  final state = ref.read(liveProvider);
  return state.me?.id == viewer &&
          state.extended72 &&
          !state.offline &&
          !state.busy
      ? state
      : null;
}

bool _isPlaceEvent70(Json event) => const {
  'placeAnswer',
  'placeComment',
  'placeReply',
  'placeReturn',
}.contains(event['kind']);

/// Reject stale activity from a different round, branch or account.
/// No answer text, vote, comment or user-entered metadata is taken from it.
Iterable<Json> _checkedActivity70(
  Community board,
  Json places,
  Map<String, Json> branches,
  Object? raw,
) sync* {
  if (raw is! List) return;
  Map<String, Json>? canonical;
  final sent = {
    for (final row in raw.whereType<Json>())
      if (row['kind'] != 'branch71') row['id'],
  };
  for (final event in raw.whereType<Json>()) {
    if (event['kind'] == 'branch71') {
      if (_validBranchEvent71(board, branches, event) &&
          sent.add(event['id'])) {
        yield {
          'id': event['id'],
          'post': event['post'],
          'actor': event['actor'],
          'kind': 'branch71',
          'branch': event['branch'],
          'created_at': event['created_at'],
        };
      }
      continue;
    }
    if (!_isPlaceEvent70(event)) {
      yield event;
      continue;
    }
    canonical ??= placeEvents70(places, board.me?.id ?? '');
    final valid = canonical[event['id']];
    if (valid == null ||
        !board.members.containsKey(valid['actor']) ||
        board.blocked.any((m) => m.id == valid['actor']) ||
        !valid.entries.every((pair) => event[pair.key] == pair.value)) {
      continue;
    }
    canonical.remove(event['id']);
    yield valid;
  }
}

class _PlaceAlert70 extends ConsumerWidget {
  const _PlaceAlert70({
    required this.event,
    required this.state,
    required this.masked,
  });
  final Json event;
  final LiveState state;
  final bool masked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scenario = event['scenario'] as String;
    final author = state.board?.members[event['actor']];
    final stock = placeRounds69[scenario];
    final own = (state.place69['prompts'] as List? ?? const [])
        .whereType<Json>()
        .where((row) => row['id'] == scenario)
        .firstOrNull;
    final prompt = stock != null ? context.tr(stock.prompt) : own?['prompt'];
    if (author == null || prompt is! String) return const SizedBox.shrink();
    final title = switch (event['kind']) {
      'placeAnswer' => context.tr('جاوب على سؤالك'),
      'placeComment' => context.tr('علّق على إجابتك'),
      'placeReply' => context.tr('ردّ على تعليقك'),
      _ => context.tr('رجع يحكي اللي حصل'),
    };
    final colors = Theme.of(context).colorScheme;
    final fresh = state.unread(event);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Paper(
        padding: EdgeInsets.zero,
        child: InkWell(
          key: ValueKey('live-event-${event['id']}'),
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            final who = state.me?.id;
            final latest = await _latestCommunity72(context, ref, who);
            if (!context.mounted || who == null || latest == null) return;
            final current = placeEvents70(latest.place69, who)[event['id']];
            if (current == null ||
                !current.entries.every(
                  (pair) => event[pair.key] == pair.value,
                )) {
              notice(context, context.tr('المشاركة دي مبقتش متاحة.'));
              return;
            }
            unawaited(ref.read(liveProvider.notifier).readAlert94(event));
            await _openPlace69(context, scenario: scenario);
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Badge(
                      isLabelVisible: fresh,
                      child: masked
                          ? const SizedBox(
                              width: 45,
                              height: 40,
                              child: CharacterScene.invite(),
                            )
                          : PersonaAvatar(index: author.avatar, size: 40),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        masked ? title : '${author.name} · $title',
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.55,
                          fontWeight: fresh ? FontWeight.bold : FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_forward_rounded, size: 20),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  prompt,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textDirection: contentDirection(prompt, null),
                  style: const TextStyle(fontSize: 15, height: 1.65),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      context.tr('لو كنت مكاني'),
                      style: TextStyle(
                        color: colors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      _age(
                        context,
                        DateTime.parse(event['created_at'] as String),
                      ),
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 13,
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
