part of 'network.dart';

/// A pulse invalidates the other view. It contains no identity, session,
/// reaction or message. The receiving side resolves its own fresh projection.
class LocalEvents69 extends ChangeNotifier {
  LocalEvents69? _other;
  VoidCallback? _onNew;
  void update(LiveState? old, LiveState now) {
    if (_ended ||
        old == null ||
        now.me == null ||
        old.me?.id != now.me?.id ||
        now.busy ||
        now.offline) {
      return;
    }
    final known = old.activity
        .map((item) => (item['kind'], item['id'], item['created_at']))
        .toSet();
    if ((now.hasUnreadDirect && !old.hasUnreadDirect) ||
        now.activity.any(
          (item) =>
              now.unread(item) &&
              !known.contains((item['kind'], item['id'], item['created_at'])),
        )) {
      _onNew?.call();
    }
  }

  bool _queued = false;
  bool _ended = false;
  void publish() {
    if (_queued || _ended) return;
    _queued = true;
    scheduleMicrotask(() {
      _queued = false;
      final target = _other;
      if (!_ended && target != null && !target._ended) target.notifyListeners();
    });
  }

  @override
  void dispose() {
    _ended = true;
    _other = null;
    _onNew = null;
    super.dispose();
  }
}

class _Dual69 extends StatefulWidget {
  const _Dual69({
    required this.locale,
    required this.onExit,
    required this.vault,
  });
  final Locale? locale;
  final VoidCallback onExit;
  final VaultAction? vault;
  @override
  State<_Dual69> createState() => _DualState69();
}

class _DualState69 extends State<_Dual69> {
  late final pair = LocalWorld.pair69();
  final events = [LocalEvents69(), LocalEvents69()];
  final sides = [GlobalKey(), GlobalKey()];
  int selected = 0;
  bool alerts = false;
  final unread = <int>{};
  void incoming(int i) {
    scheduleMicrotask(() {
      if (!mounted) return;
      if (alerts && !localAlert69(tr('غريب · نشاط جديد في التجربة المحلية'))) {
        setState(() => alerts = false);
      }
      if (i != selected) setState(() => unread.add(i));
    });
  }

  Future<void> toggle(BuildContext ctx) async {
    if (alerts) {
      setState(() => alerts = false);
      return;
    }
    final ok = await enableLocalAlerts69();
    if (!mounted || !ctx.mounted) return;
    setState(
      () => alerts =
          ok &&
          localAlert69(
            tr('غريب · تنبيهات التجربة شغّالة لحد ما تقفل الجلستين'),
          ),
    );
    if (!alerts) {
      notice(
        ctx,
        ctx.tr('تنبيهات الجهاز مش متاحة. تقدر تتابع النشاط جوّه غريب.'),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    events[0]._onNew = () => incoming(0);
    events[1]._onNew = () => incoming(1);
    events[0]._other = events[1];
    events[1]._other = events[0];
  }

  @override
  void dispose() {
    for (final event in events) {
      event.dispose();
    }
    super.dispose();
  }

  Widget side(int i) => LayoutBuilder(
    builder: (context, box) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(size: box.biggest, padding: EdgeInsets.zero),
      child: LocalPlayground(
        key: sides[i],
        world: i == 0 ? pair.$1 : pair.$2,
        temporary: true,
        vault: widget.vault,
        events69: events[i],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    supportedLocales: AppLanguage.locales,
    locale: widget.locale,
    localizationsDelegates: appDelegates,
    theme: ghareebTheme(false),
    darkTheme: ghareebTheme(true),
    home: Builder(
      builder: (ctx) {
        final c = Theme.of(ctx).colorScheme;
        final wide = MediaQuery.sizeOf(ctx).width >= 800;
        Future<void> exit() async {
          final yes = await _confirmAction(
            ctx,
            ctx.tr('تقفل الجلستين؟'),
            ctx.tr(
              'هترجع لتجربتك الأصلية. حسابات الجلستين ومشاركاتهم المؤقتة هتتمسح.',
            ),
            ctx.tr('اقفل الجلستين'),
          );
          if (yes && mounted) widget.onExit();
        }

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (pop, _) {
            if (!pop) exit();
          },
          child: Scaffold(
            key: const ValueKey('dual69'),
            body: SafeArea(
              child: Column(
                children: [
                  Material(
                    color: c.surface,
                    child: Row(
                      children: [
                        IconButton(
                          key: const ValueKey('dual69-exit'),
                          tooltip: ctx.tr('إغلاق'),
                          onPressed: exit,
                          icon: const Icon(Icons.close_rounded),
                        ),
                        Expanded(
                          child: Text(
                            ctx.tr('تجربة مؤقتة لحسابين'),
                            style: TextStyle(
                              color: c.primary,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('dual69-alerts'),
                          tooltip: alerts
                              ? ctx.tr('كتم تنبيهات الجهاز')
                              : ctx.tr('تفعيل تنبيهات الجهاز للتجربة'),
                          onPressed: () => toggle(ctx),
                          icon: Icon(
                            alerts
                                ? Icons.notifications_active_outlined
                                : Icons.notifications_off_outlined,
                          ),
                        ),
                        if (!wide)
                          for (int i = 0; i < 2; i++)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 5),
                              child: ChoiceChip(
                                key: ValueKey('dual69-side-$i'),
                                label: Badge(
                                  isLabelVisible: unread.contains(i),
                                  child: Text(i == 0 ? '١' : '٢'),
                                ),
                                showCheckmark: false,
                                selected: selected == i,
                                onSelected: (_) {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  setState(() {
                                    selected = i;
                                    unread.remove(i);
                                  });
                                },
                              ),
                            ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        for (int i = 0; i < 2; i++) ...[
                          if (i == 1 && wide)
                            VerticalDivider(
                              width: 3,
                              thickness: 2,
                              color: c.outlineVariant,
                            ),
                          Expanded(
                            flex: !wide && selected != i ? 0 : 1,
                            child: Offstage(
                              offstage: !wide && selected != i,
                              child: SizedBox(
                                width: wide
                                    ? null
                                    : MediaQuery.sizeOf(ctx).width,
                                child: side(i),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
