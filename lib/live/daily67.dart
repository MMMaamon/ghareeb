part of 'network.dart';

/// Somebody's story to open, whether kept on a profile or here for a day.
bool _anyStories86(LiveState state) =>
    state.picks.isNotEmpty ||
    (state.daily67['notes'] as List? ?? const []).isNotEmpty;

Future<void> _openDay86(
  BuildContext context,
  String viewer, {
  bool hidden = false,
}) => pushPage<void>(
  context,
  (_) => _DayBoard67(hidden: hidden, viewer: viewer),
  private: true,
);

class _DailyTile67 extends StatelessWidget {
  const _DailyTile67({
    required this.state,
    required this.hidden,
    required this.width,
    required this.size,
  });
  final LiveState state;
  final double width, size;
  final bool hidden;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final viewer = state.me?.id;
    if (viewer == null) return const SizedBox.shrink();
    final active = (state.daily67['notes'] as List? ?? const []).isNotEmpty;
    return SizedBox(
      width: width,
      child: InkWell(
        key: const ValueKey('daily67'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openDay86(context, viewer, hidden: hidden),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.tertiaryContainer.withValues(alpha: .5),
                border: Border.all(
                  color: active ? c.tertiary : c.outlineVariant,
                  width: 2,
                ),
              ),
              child: Stack(
                children: [
                  const Center(child: CharacterScene.listen()),
                  PositionedDirectional(
                    end: 0,
                    bottom: 0,
                    child: CircleAvatar(
                      radius: 11,
                      backgroundColor: c.tertiary,
                      child: Icon(
                        Icons.schedule_rounded,
                        color: c.onTertiary,
                        size: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                context.tr('٢٤ ساعة'),
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: c.tertiary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayBoard67 extends ConsumerStatefulWidget {
  const _DayBoard67({required this.hidden, required this.viewer});
  final String viewer;
  final bool hidden;
  @override
  ConsumerState<_DayBoard67> createState() => _DayBoardState67();
}

class _DayBoardState67 extends ConsumerState<_DayBoard67> {
  final text = TextEditingController();
  Timer? clock;
  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    clock?.cancel();
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(liveProvider);
    final game = ref.watch(_playground);
    if (!_community72(ref) || s.me?.id != widget.viewer) {
      return const Scaffold();
    }
    final locked = s.busy || s.offline;
    final c = Theme.of(context).colorScheme;
    final now = (game?.world.clock ?? DateTime.now()).millisecondsSinceEpoch;
    final rows = (s.daily67['notes'] as List? ?? const [])
        .whereType<Json>()
        .where((e) => now - (e['start'] as int) < Duration.millisecondsPerDay)
        .toList();
    final muted = (s.daily67['muted'] as List? ?? const []).whereType<String>();
    final mine = rows.any((r) => r['member'] == s.me!.id);
    Future<void> act(Json input) async {
      if (!mounted || !canOpenPage(context) || !_readCommunity72(ref)) return;
      final current = ref.read(liveProvider);
      if (current.me?.id != widget.viewer || current.busy || current.offline) {
        return;
      }
      final ok = await _act(context, ref, 'daily67', input);
      if (ok && mounted && input['task'] == 'post') text.clear();
    }

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('٢٤ ساعة'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 690),
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Text(
                  context.tr('تفصيلة من يومك'),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  game == null
                      ? context.tr(
                          'حكاية واحدة لكل شخص. بتظهر للأعضاء لمدة يوم ومش بتتضاف لبروفايلك.',
                        )
                      : context.tr(
                          'حكاية واحدة لكل شخص. بتظهر للمجتمع المحلي لمدة يوم، ومش بتتضاف لبروفايلك.',
                        ),
                  style: TextStyle(color: c.onSurfaceVariant, height: 1.6),
                ),
                const SizedBox(height: 14),
                if (!mine)
                  Paper(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          key: const ValueKey('daily67-body'),
                          controller: text,
                          minLines: 2,
                          maxLines: 6,
                          maxLength: 240,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: context.tr('إيه الموقف اللي شاغلك؟'),
                          ),
                        ),
                        FilledButton(
                          key: const ValueKey('daily67-publish'),
                          onPressed: locked || text.text.trim().runes.length < 6
                              ? null
                              : () => act({
                                  'task': 'post',
                                  'body': text.text.trim(),
                                }),
                          child: Text(context.tr('انشر لمدة يوم')),
                        ),
                      ],
                    ),
                  ),
                for (final row in rows) ...[
                  const SizedBox(height: 12),
                  Paper(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                row['member'] == s.me!.id
                                    ? context.tr('حكايتي')
                                    : widget.hidden
                                    ? context.tr('حكاية النهارده')
                                    : s.board!.members[row['member']]?.name ??
                                          '',
                                style: TextStyle(
                                  color: c.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              context.tr('باقي {0} ساعة', [
                                ((Duration.millisecondsPerDay -
                                            now +
                                            (row['start'] as int)) /
                                        Duration.millisecondsPerHour)
                                    .ceil()
                                    .toString(),
                              ]),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _MessageWords(
                          id: "day-${row['id']}",
                          locked: false,
                          body: row['body'] as String,
                          style: const TextStyle(fontSize: 18, height: 1.7),
                        ),
                        const Divider(),
                        if (row['member'] == s.me!.id)
                          TextButton(
                            key: const ValueKey('daily67-remove'),
                            onPressed: locked
                                ? null
                                : () =>
                                      act({'task': 'delete', 'id': row['id']}),
                            child: Text(context.tr('سحب الحكاية')),
                          )
                        else
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              TextButton(
                                onPressed: () => _profile(
                                  context,
                                  row['member'] as String,
                                  revealed: !widget.hidden,
                                ),
                                child: Text(context.tr('شوفه في موقف تاني')),
                              ),
                              TextButton(
                                key: ValueKey("daily67-hide-${row['id']}"),
                                onPressed: locked
                                    ? null
                                    : () => act({
                                        'task': 'mute',
                                        'member': row['member'],
                                        'enabled': true,
                                      }),
                                child: Text(
                                  context.tr('إخفاء حكاياته المؤقتة'),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
                for (final id in muted)
                  TextButton(
                    onPressed: locked
                        ? null
                        : () => act({
                            'task': 'mute',
                            'member': id,
                            'enabled': false,
                          }),
                    child: Text(
                      context.tr('إظهار حكايات {0}', [
                        widget.hidden
                            ? context.tr('غريب')
                            : s.board!.members[id]?.name ?? '',
                      ]),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
