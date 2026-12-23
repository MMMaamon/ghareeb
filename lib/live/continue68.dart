part of 'network.dart';

/// Resume one exact exchange across refreshes. This is a view of public
/// replies addressed to me. Cycling suggestions never marks a reply read.
class _Continue68 extends ConsumerStatefulWidget {
  const _Continue68({required this.hidden});
  final bool hidden;
  @override
  ConsumerState<_Continue68> createState() => _Continue68State();
}

class _Continue68State extends ConsumerState<_Continue68> {
  String? selected;
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveProvider);
    final b = state.board;
    if (!_community72(ref) || b == null || b.me == null) {
      return const SizedBox.shrink();
    }
    final index = _circleIndex(b);
    final pending = _toAnswer(b, '')
        .where(
          (e) => index.visible(e.response.id) && _canDiscussWith(b, e.response),
        )
        .toList(growable: false);
    if (pending.isEmpty) return const SizedBox.shrink();
    final row =
        pending.where((e) => e.response.id == selected).firstOrNull ??
        pending.first;
    final reply = row.response;
    final c = Theme.of(context).colorScheme;
    final tone = _heardInk(context);
    final label =
        reply.checkIn?.label ??
        reply.replyStyle?.label ??
        reply.publicEffect?.label;
    return Padding(
      key: const ValueKey('continue68'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Paper(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 40,
                  height: 34,
                  child: CharacterScene.listen(),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    context.tr('نكمّل كلامنا؟'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (pending.length > 1)
                  IconButton(
                    key: const ValueKey('continue68-next'),
                    tooltip: context.tr('ردّ تاني ليك'),
                    icon: const Icon(Icons.refresh_rounded, size: 21),
                    onPressed: () => setState(
                      () => selected =
                          pending[(pending.indexOf(row) + 1) % pending.length]
                              .response
                              .id,
                    ),
                  ),
              ],
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey('continue68-read-${reply.id}'),
                onTap: () =>
                    _openBranch68(context, reply.id, hidden: widget.hidden),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsetsDirectional.only(start: 9),
                        decoration: BoxDecoration(
                          border: BorderDirectional(
                            start: BorderSide(
                              width: 3,
                              color: c.primaryContainer,
                            ),
                          ),
                        ),
                        child: Text(
                          row.prompt.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textDirection: contentDirection(
                            row.prompt.body,
                            null,
                          ),
                          style: TextStyle(
                            color: c.onSurfaceVariant,
                            fontSize: 14,
                            height: 1.6,
                          ),
                        ),
                      ),
                      Text(
                        [context.tr('ردّ على كلامك'), ?label].join(' · '),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: tone,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        reply.isVoice ? reply.spokenLine : reply.body,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        textDirection: contentDirection(reply.body, null),
                        style: TextStyle(
                          color: c.onSurface,
                          fontSize: 16,
                          height: 1.67,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.tonal(
                  key: ValueKey('continue68-reply-${reply.id}'),
                  onPressed: state.busy || state.offline
                      ? null
                      : () {
                          final board = ref.read(liveProvider).board;
                          if (board == null ||
                              board.me?.id != b.me!.id ||
                              !_circleAnchorMatches(board, reply)) {
                            return;
                          }
                          _composeLive(
                            context,
                            parent: row.root.id,
                            replyTo: reply.id,
                          );
                        },
                  child: Text(context.tr('ردّ')),
                ),
                TextButton(
                  key: const ValueKey('continue68-person'),
                  onPressed: () => _profile(
                    context,
                    reply.authorId,
                    fromEntry: reply,
                    revealed: !widget.hidden,
                  ),
                  child: Text(context.tr('من مواقفه')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
