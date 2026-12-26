part of 'network.dart';

/// Keep a single session shell as the destination of tab switches. A normal
/// back still unwinds one detail at a time, preserving the scroll positions.
Future<void> _detail94(
  BuildContext context,
  WidgetBuilder builder, {
  String? person,
  String? post,
  bool visible = true,
}) async {
  if (!canOpenPage(context)) return;
  final shell = context.widget is _Shell67
      ? context.widget as _Shell67
      : context.findAncestorWidgetOfExactType<_Shell67>();
  // Home shortcuts are built by the page state itself, one level above
  // its shell. Their callbacks must target the same session as feed rows.
  final scope = ProviderScope.containerOf(context, listen: false);
  final home =
      shell?.home ??
      (context is StatefulElement &&
              context.state is _SocialHomeState &&
              _scopeCommunity72(scope)
          ? context.state as _SocialHomeState
          : null);
  if (home == null) {
    await pushPage<void>(context, builder, private: true);
    return;
  }
  if (!home.mounted) return;
  final root = ModalRoute.of(home.context);
  final owner = scope.read(liveProvider).me?.id;
  if (root == null || owner == null) return;
  void change(int tab) {
    if (!home.mounted ||
        !root.isActive ||
        scope.read(liveProvider).me?.id != owner) {
      return;
    }
    home.go(tab, returning: true);
    root.navigator!.popUntil((r) => identical(r, root));
  }

  // A reload may resume a public discussion. Never encode a private
  // conversation, a search term or a hidden member in the browser address.
  final uri = Uri.base;
  final shared = post != null
      ? {'post': post}
      : visible && person != null && person != owner
      ? {'person': person}
      : null;
  final link =
      shared != null &&
      scope.read(_playground) == null &&
      _uuid.hasMatch(shared.values.single) &&
      uri.fragment.isEmpty &&
      (uri.query.isEmpty || liveFocus(uri).isNotEmpty);
  final address = link
      ? Uri(path: '/', queryParameters: shared).toString()
      : null;
  if (address != null) publicPage94(address);
  try {
    await pushPage<void>(
      context,
      (ctx) => _Shell67(
        home: home,
        detail: true,
        page: person == owner ? 7 : -1,
        go: change,
        search: false,
        hidden: false,
        topic: null,
        query: (_) {},
        toggleAliases: () {},
        toggleSearch: () {},
        child: builder(ctx),
      ),
      private: true,
    );
  } finally {
    if (address != null &&
        home.mounted &&
        scope.read(liveProvider).me?.id == owner &&
        Uri.base.query == Uri.parse(address).query) {
      publicPage94(
        root.isCurrent
            ? '/'
            : Uri(path: '/', query: uri.hasQuery ? uri.query : null).toString(),
      );
    }
  }
}

/// The complete set of sections stays in sight. For wider translations
/// and large print use two rows instead of truncating or hiding the last tab.
class _Sections94 extends StatelessWidget {
  const _Sections94(this.items, this.active, this.select);
  final Map<String, String> items;
  final String active;
  final ValueChanged<String> select;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        const style = TextStyle(fontWeight: FontWeight.w700, fontSize: 14);
        final textScale = MediaQuery.textScalerOf(context);
        final widest = items.values
            .map((label) {
              final line = TextPainter(
                text: TextSpan(
                  style: DefaultTextStyle.of(context).style.merge(style),
                  text: label,
                ),
                textDirection: Directionality.of(context),
                textScaler: textScale,
              )..layout();
              final span = line.width + 18;
              line.dispose();
              return span;
            })
            .reduce(math.max);
        final n = widest * items.length <= box.maxWidth
            ? items.length
            : items.length == 4 && box.maxWidth >= widest * 2
            ? 2
            : items.length == 3 && box.maxWidth >= textScale.scale(218)
            ? 3
            : box.maxWidth >= textScale.scale(180)
            ? 2
            : 1;
        return Material(
          color: c.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          child: Wrap(
            children: [
              for (final e in items.entries)
                SizedBox(
                  width: box.maxWidth / n,
                  child: Semantics(
                    button: true,
                    selected: e.key == active,
                    child: InkWell(
                      key: ValueKey(e.key),
                      borderRadius: BorderRadius.circular(15),
                      onTap: () => select(e.key),
                      child: Ink(
                        decoration: BoxDecoration(
                          color: e.key == active ? c.primaryContainer : null,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Container(
                          alignment: Alignment.center,
                          constraints: const BoxConstraints(minHeight: 46),
                          padding: const EdgeInsets.symmetric(
                            vertical: 7,
                            horizontal: 5,
                          ),
                          child: Text(
                            e.value,
                            textAlign: TextAlign.center,
                            style: style.copyWith(
                              height: 1.4,
                              color: e.key == active
                                  ? c.onPrimaryContainer
                                  : c.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// Fold Arabic diacritics, tatweel and common alif variants for search only.
final _vowels94 = RegExp(r'[\u0640\u064B-\u065F\u0670]');
final _alif94 = RegExp('[اأإآٱ]');
String _search94(String text) => text
    .trim()
    .toLowerCase()
    .replaceAll(_vowels94, '')
    .replaceAll(_alif94, 'ا')
    .replaceAll(RegExp(r'\s+'), ' ');

class _SearchBox94 extends StatefulWidget {
  const _SearchBox94({required this.onQuery, required this.saved});
  final ValueChanged<String> onQuery;
  final bool saved;
  @override
  State<_SearchBox94> createState() => _SearchState94();
}

class _SearchState94 extends State<_SearchBox94> {
  final text = TextEditingController();
  final focus = FocusNode();
  @override
  void dispose() {
    text.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    key: const ValueKey('live-search'),
    controller: text,
    focusNode: focus,
    autofocus: true,
    onChanged: widget.onQuery,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search),
      hintText: widget.saved
          ? context.tr('ابحث في المحفوظات')
          : context.tr('ابحث في المواقف والردود'),
      suffixIcon: ValueListenableBuilder(
        valueListenable: text,
        builder: (context, value, _) => value.text.isEmpty
            ? const SizedBox.shrink()
            : IconButton(
                key: const ValueKey('search-clear94'),
                tooltip: context.tr('امسح البحث'),
                icon: const Icon(Icons.cancel_outlined),
                onPressed: () {
                  text.clear();
                  widget.onQuery('');
                  focus.requestFocus();
                },
              ),
      ),
    ),
  );
}
