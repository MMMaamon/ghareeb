part of 'network.dart';

bool _canDiscover(Community board, Entry entry) =>
    board.me?.id != entry.authorId &&
    _circleAnchorMatches(board, entry) &&
    _circleIndex(board).people.contains(entry.authorId);

class _CircleHome extends StatelessWidget {
  const _CircleHome({required this.hidden});
  final bool hidden;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return TextButton(
      key: const ValueKey('circle-home'),
      onPressed: () => _openCircle(context, hidden),
      style: TextButton.styleFrom(
        padding: const EdgeInsetsDirectional.only(start: 2, end: 6),
        foregroundColor: c.onSurface,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 39, height: 36, child: CharacterScene.invite()),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              context.tr('ناس من المواقف'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.arrow_forward_rounded, size: 18, color: c.primary),
        ],
      ),
    );
  }
}

/// Render the actual public words, including the distinction between what
/// someone would say and why. No label is inferred from the prose.
class _CircleWords extends StatelessWidget {
  const _CircleWords(this.entry, {this.compact = false});
  final Entry entry;
  final bool compact;
  @override
  Widget build(BuildContext context) =>
      _EntryWords(entry, child: _original(context));

  Widget _original(BuildContext context) {
    if (entry.heard != null) return _HeardWords(entry, compact: compact);
    if (entry.isVoice) return _VoiceText(entry, compact: compact);
    if (entry.ground != null) return _GroundText(entry, compact: compact);
    if (entry.practice case final practice?) {
      return _PracticeBody(practice, compact: compact);
    }
    return Text(
      entry.body,
      textDirection: contentDirection(entry.body, null),
      maxLines: compact ? 6 : null,
      overflow: compact ? TextOverflow.ellipsis : null,
      style: TextStyle(
        height: 1.7,
        fontSize: 17,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

/// Quoted context is visually distinct from the words the featured person
/// wrote. It opens the exact addressee, even for a reply under a reply.
class _CircleContext extends StatelessWidget {
  const _CircleContext(this.source, {required this.hidden});
  final Entry source;
  final bool hidden;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final line = source.isVoice ? source.spokenLine : source.body;
    return Material(
      color: c.surfaceContainerLow,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        key: ValueKey('circle-context-${source.id}'),
        borderRadius: BorderRadius.circular(13),
        onTap: () => _thread(context, source.id, hidden: hidden),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.format_quote_rounded, size: 20, color: c.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      context.tr('ردّ على'),
                      style: TextStyle(
                        fontSize: 13,
                        color: c.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      line,
                      textDirection: contentDirection(line, null),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        height: 1.55,
                        fontSize: 15,
                        color: c.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.open_in_new_rounded,
                size: 17,
                color: c.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleFollow extends ConsumerWidget {
  const _CircleFollow({
    required this.entry,
    required this.hidden,
    required this.placement,
  });
  final Entry entry;
  final bool hidden;
  final String placement;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    final board = s.board;
    final id = entry.authorId;
    final viewer = s.me?.id;
    if (board == null ||
        viewer == null ||
        viewer == id ||
        !_community72(ref) ||
        !_circleAnchorMatches(board, entry)) {
      return const SizedBox.shrink();
    }
    final following = s.following.contains(id);
    final c = Theme.of(context).colorScheme;
    return FilledButton(
      key: ValueKey('circle-follow-$placement-$id'),
      style: FilledButton.styleFrom(
        backgroundColor: following ? c.primaryContainer : c.primary,
        foregroundColor: following ? c.onPrimaryContainer : c.onPrimary,
        minimumSize: const Size(120, 48),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      ),
      onPressed: s.busy || s.offline
          ? null
          : () => _changeCircleFollow(
              context,
              ref,
              entry,
              hidden: hidden,
              viewer: viewer,
              following: following,
            ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(following ? Icons.check_rounded : Icons.add_rounded, size: 20),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              following ? context.tr('بتابع الشخصية دي') : context.tr('متابعة'),
              style: const TextStyle(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

/// Following sends a notification. Never send one just because someone
/// opened a comparison, and recheck the same speaker after confirmation.
Future<void> _changeCircleFollow(
  BuildContext context,
  WidgetRef ref,
  Entry entry, {
  required bool hidden,
  required String viewer,
  required bool following,
}) async {
  if (!canOpenPage(context) || !_readCommunity72(ref)) return;
  final member = entry.authorId;
  bool valid(LiveState s) {
    final b = s.board;
    return b != null &&
        s.me?.id == viewer &&
        viewer != member &&
        b.members.containsKey(member) &&
        !s.offline &&
        !s.busy &&
        s.following.contains(member) == following &&
        _circleAnchorMatches(b, entry);
  }

  final state = ref.read(liveProvider);
  if (!valid(state)) return;
  final mutual = state.talksTo(member);
  final yes = await showPageDialog<bool>(
    context: context,
    builder: (dialog) => Consumer(
      builder: (ctx, dialogRef, _) {
        final latest = dialogRef.watch(liveProvider);
        final ok =
            valid(latest) &&
            _community72(dialogRef) &&
            latest.talksTo(member) == mutual;
        final who = latest.board?.members[member];
        return AlertDialog(
          scrollable: true,
          title: Text(
            following
                ? ctx.tr('إلغاء متابعة الشخصية دي؟')
                : ctx.tr('تابع الشخصية دي؟'),
          ),
          content: !ok || who == null
              ? Text(ctx.tr('المواقف دي مبقتش متاحة.'))
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hidden)
                      const SizedBox(height: 61, child: CharacterScene.invite())
                    else
                      Row(
                        children: [
                          PersonaAvatar(index: who.avatar, size: 42),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              who.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(ctx).colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        entry.isVoice ? entry.spokenLine : entry.body,
                        textDirection: contentDirection(entry.body, null),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, height: 1.6),
                      ),
                    ),
                    if (!following || mutual) ...[
                      const SizedBox(height: 14),
                      Text(
                        following
                            ? ctx.tr('إلغاء المتابعة أو الحظر بيقفل المحادثة.')
                            : ctx.tr(
                                'هيوصله إشعار بالمتابعة، وهيقدر يشوف لقبك. منشوراته وردوده هتظهر في «بتابعهم».',
                              ),
                        style: const TextStyle(fontSize: 16, height: 1.65),
                      ),
                    ],
                  ],
                ),
          actions: [
            TextButton(
              key: const ValueKey('circle-cancel'),
              onPressed: () => closePage(ctx, false),
              child: Text(ctx.tr('إلغاء')),
            ),
            if (ok)
              FilledButton(
                key: const ValueKey('circle-confirm'),
                onPressed: () => closePage(ctx, true),
                child: Text(
                  following ? ctx.tr('إلغاء المتابعة') : ctx.tr('متابعة'),
                ),
              ),
          ],
        );
      },
    ),
  );
  if (yes != true || !context.mounted || !_readCommunity72(ref)) return;
  final latest = ref.read(liveProvider);
  if (!valid(latest) || latest.talksTo(member) != mutual) return;
  await _act(context, ref, 'follow', {'member': member, 'enabled': !following});
}

/// One small action next to the words that prompted the follow. Existing
/// connections keep their controls in the menu to avoid accidental removal.
class _CircleQuick extends ConsumerWidget {
  const _CircleQuick(this.entry, {required this.hidden, this.onDark = false});
  final bool onDark;
  final Entry entry;
  final bool hidden;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!_community72(ref)) return const SizedBox.shrink();
    final state = ref.watch(liveProvider);
    final viewer = state.me?.id;
    final board = state.board;
    if (viewer == null ||
        viewer == entry.authorId ||
        board == null ||
        state.following.contains(entry.authorId) ||
        !_circleAnchorMatches(board, entry)) {
      return const SizedBox.shrink();
    }
    final press = state.busy || state.offline
        ? null
        : () => _changeCircleFollow(
            context,
            ref,
            entry,
            hidden: hidden,
            viewer: viewer,
            following: false,
          );
    final key = ValueKey('circle-quick-${entry.id}');
    final label = context.tr('متابعة');
    if (MediaQuery.sizeOf(context).width < 365 ||
        MediaQuery.textScalerOf(context).scale(15) > 18) {
      return IconButton(
        key: key,
        onPressed: press,
        tooltip: label,
        color: onDark ? Colors.white : null,
        icon: const Icon(Icons.person_add_alt_rounded, size: 21),
      );
    }
    return TextButton.icon(
      key: key,
      onPressed: press,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        foregroundColor: onDark ? Colors.white : null,
        backgroundColor: onDark ? Colors.white12 : null,
        minimumSize: const Size(56, 44),
      ),
      icon: const Icon(Icons.add_rounded, size: 18),
      label: Text(
        label,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
      ),
    );
  }
}
