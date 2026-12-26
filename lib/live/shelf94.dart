part of 'network.dart';

/// The shelf stores references. Never keep a copy of someone's post,
/// question, nickname or answer after they remove it or block the reader.
class _MarkPlace94 extends ConsumerWidget {
  const _MarkPlace94(this.id, {this.disabled = false});
  final String id;
  final bool disabled;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    final on = (s.safety67['places94'] as List? ?? const []).contains(id);
    return IconButton(
      key: ValueKey('place-bookmark94-$id'),
      tooltip: on
          ? context.tr('إزالة من المحفوظات')
          : context.tr('احفظ الموقف'),
      icon: Icon(on ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded),
      onPressed: disabled || s.busy || s.offline
          ? null
          : () => _act(
              context,
              ref,
              'safety67',
              {'choice': 'savePlace94', 'scenario': id, 'enabled': !on},
              success: on
                  ? null
                  : context.tr('هتلاقيه في «المحفوظات» تحت «مواقف»'),
            ),
    );
  }
}

class _SavedPlaces94 extends ConsumerWidget {
  const _SavedPlaces94({required this.query});
  final String query;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    final available = {
      for (final q in _prompts70(s)) q['id']: q['prompt'] as String,
    };
    final items = <(String, String)>[];
    for (final id
        in (s.safety67['places94'] as List? ?? const []).whereType<String>()) {
      final official = placeRounds69[id];
      final text = official == null
          ? available[id]
          : context.tr(official.prompt);
      if (text != null && _search94(text).contains(query)) {
        items.add((id, text));
      }
    }
    return ListView(
      key: PageStorageKey(('shelf-places', query)),
      padding: const EdgeInsets.all(12),
      children: [
        if (items.isEmpty) _EmptyShelf94(query: query, people: false),
        for (final (id, text) in items)
          Card(
            child: ListTile(
              key: ValueKey('saved-place94-$id'),
              leading: const SizedBox(
                width: 40,
                height: 40,
                child: CharacterScene.invite(),
              ),
              title: Text(text, textDirection: contentDirection(text, null)),
              subtitle: Text(context.tr('لو كنت مكاني')),
              onTap: () => _openPlace69(context, scenario: id),
              trailing: _MarkPlace94(id),
            ),
          ),
      ],
    );
  }
}

class _Favorites93 extends ConsumerWidget {
  const _Favorites93({required this.query});
  final String query;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(liveProvider);
    final board = s.board!;
    final hidden = ref.watch(_names91) == Names91.hidden;
    final ids = _favorites93(s);
    final rows = <Widget>[];
    for (final id in ids) {
      final person = board.members[id]!;
      final exchange = _moments92(board, id).firstOrNull;
      final line = exchange?.again ?? exchange?.response;
      final label = hidden ? context.tr('من مواقفه') : person.name;
      if (query.isNotEmpty &&
          !(_search94(label).contains(query) ||
              _search94(line?.body ?? '').contains(query))) {
        continue;
      }
      rows.add(
        Card(
          child: ListTile(
            key: ValueKey('favorite93-$id'),
            leading: hidden
                ? const SizedBox(
                    width: 40,
                    height: 40,
                    child: CharacterScene.listen(),
                  )
                : PersonaAvatar(index: person.avatar, size: 42),
            title: Text(label),
            subtitle: line == null
                ? null
                : Text(
                    line.body,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textDirection: contentDirection(line.body, null),
                  ),
            onTap: () =>
                _profile(context, id, revealed: !hidden, fromEntry: line),
            trailing: IconButton(
              tooltip: context.tr('إزالة من قائمتي'),
              onPressed: s.busy || s.offline
                  ? null
                  : () => _act(context, ref, 'safety67', {
                      'choice': 'favorite93',
                      'member': id,
                      'enabled': false,
                    }),
              icon: const Icon(Icons.bookmark_remove_outlined),
            ),
          ),
        ),
      );
    }
    return ListView(
      key: PageStorageKey(('favorites93', query)),
      padding: const EdgeInsets.all(12),
      children: [
        if (rows.isEmpty)
          _EmptyShelf94(query: query, people: true)
        else
          ...rows,
      ],
    );
  }
}

class _EmptyShelf94 extends StatelessWidget {
  const _EmptyShelf94({required this.query, required this.people});
  final String query;
  final bool people;
  @override
  Widget build(BuildContext context) => Paper(
    child: Column(
      children: [
        const SizedBox(height: 88, child: CharacterScene.listen()),
        Text(
          query.isNotEmpty
              ? context.tr('مفيش نتائج')
              : people
              ? context.tr('احفظ الشخصية من صفحتها وارجع لمواقفها هنا.')
              : context.tr('احفظ سؤال من «لو كنت مكاني» وارجع له هنا.'),
          textAlign: TextAlign.center,
        ),
        if (query.isEmpty)
          TextButton(
            onPressed: () =>
                people ? _openPeople69(context) : _openPlace69(context),
            child: Text(
              people
                  ? context.tr('اكتشف ناس من مواقفهم')
                  : context.tr('لو كنت مكاني'),
            ),
          ),
      ],
    ),
  );
}
