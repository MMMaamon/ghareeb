part of 'network.dart';

/// Only explicit demo launches construct this boundary. Each switch replaces
/// the entire navigator, provider tree and transport, including any drafts.
class LocalPlayground extends StatefulWidget {
  const LocalPlayground({
    super.key,
    this.temporary = false,
    this.store,
    this.world,
    this.vault,
    this.hosted = false,
    this.nameless = false,
    this.events69,
  });
  final bool temporary, hosted;

  /// Opens as a reader who chose to read without nicknames would see it.
  final bool nameless;
  final LocalEvents69? events69;
  final SharedPreferences? store;
  final LocalWorld? world;
  final VaultAction? vault;

  @override
  State<LocalPlayground> createState() => _PlaygroundState();
}

final _playground = Provider<_PlaygroundState?>((ref) => null);

class _PlaygroundState extends State<LocalPlayground> {
  late LocalWorld world;
  late PlaygroundClient client;
  final trial = TrialStore();
  bool classic = false, dual = false;
  Locale? practiceLocale;
  // Survives a trip to the practice screens only. Never goes into storage.
  _SessionKeys? unlocked;
  late bool temporary;

  @override
  void initState() {
    super.initState();
    temporary = widget.temporary;
    if (widget.nameless) trial.setString(_namesKey91, Names91.hidden.name);
    LocalWorld? restored;
    if (!temporary && widget.world == null) {
      final raw = readPlayground();
      if (raw != null) {
        try {
          restored = LocalWorld.decode(raw);
        } catch (_) {
          writePlayground(null);
        }
      }
    }
    world = widget.world ?? restored ?? LocalWorld.seeded();
    _connect();
  }

  void save({bool redraw = true}) {
    if (!mounted) return;
    if (widget.events69 case final events?) {
      if (redraw) events.publish();
      return;
    }
    if (temporary) return;
    if (!writePlayground(world.encode())) {
      writePlayground(null);
      if (redraw) {
        setState(() => temporary = true);
      } else {
        temporary = true;
      }
    }
  }

  void _connect() {
    client = PlaygroundClient(
      world,
      persist: save,
      vault: widget.vault ?? webVault,
    );
    save(redraw: false);
  }

  void _switch(String choice) {
    if (!mounted) return;
    if (choice == 'public') {
      if (widget.hosted) openSite('/');
      return;
    }
    client.close();
    setState(() {
      dual = choice == 'dual';
      classic = choice == 'classic';
      if (!dual && !classic && choice != 'return') unlocked = null;
      if (choice == 'reset') {
        if (!widget.temporary) writePlayground(null);
        world = LocalWorld.seeded();
        temporary = widget.temporary;
      } else if (choice == 'auth') {
        world.leave();
      } else if (world.examples.contains(choice)) {
        world.useExample(choice);
      }
      if (!classic && !dual) _connect();
    });
  }

  @override
  void dispose() {
    client.close();
    unlocked = null;
    trial.retire();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (dual) {
      return _Dual69(
        locale: practiceLocale,
        onExit: () => _switch('return'),
        vault: widget.vault,
      );
    }
    if (classic) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        supportedLocales: AppLanguage.locales,
        locale: practiceLocale,
        localizationsDelegates: appDelegates,
        theme: ghareebTheme(false),
        darkTheme: ghareebTheme(true),
        home: Builder(
          builder: (ctx) => Material(
            child: SafeArea(
              child: Column(
                children: [
                  TextButton.icon(
                    key: const ValueKey('local-return'),
                    onPressed: () => _switch('return'),
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: Text(ctx.tr('ارجع للمجتمع المحلي')),
                  ),
                  Expanded(
                    child: widget.temporary || widget.store == null
                        ? const DemoBoundary.trial(embedded: true)
                        : DemoBoundary(store: widget.store!, embedded: true),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return ProviderScope(
      key: ObjectKey(client),
      overrides: [
        _playground.overrideWithValue(this),
        liveHttpProvider.overrideWithValue(client),
        liveVaultProvider.overrideWithValue(widget.vault ?? webVault),
        liveLocationProvider.overrideWithValue(Uri(path: '/')),
        localStoreProvider.overrideWithValue(trial),
      ],
      child: const LiveNetwork(),
    );
  }
}

Future<void> _pickLocal(BuildContext context, WidgetRef ref) async {
  final game = ref.read(_playground);
  final s = ref.read(liveProvider);
  if (game == null ||
      s.busy ||
      s.recoveryCode != null ||
      !canOpenPage(context)) {
    return;
  }
  final before = game.client;
  final choice = await showPageSheet<String>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (ctx) => _LocalMenu(game),
  );
  if (!context.mounted ||
      choice == null ||
      game.client != before ||
      ref.read(liveProvider).busy) {
    return;
  }
  if (choice == 'reset') {
    final yes = await showPageDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('تمسح المجتمع المحلي؟')),
        content: Text(
          ctx.tr(
            'هتتمسح حسابات التجربة ومنشوراتها ورسائلها من التبويب ده. حسابك الحقيقي مش هيتأثر.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => closePage(ctx, false),
            child: Text(ctx.tr('إلغاء')),
          ),
          FilledButton(
            key: const ValueKey('local-reset-confirm'),
            onPressed: () => closePage(ctx, true),
            child: Text(ctx.tr('ابدأ من جديد')),
          ),
        ],
      ),
    );
    if (!context.mounted || yes != true || game.client != before) return;
  }
  if (choice == 'classic' || choice == 'dual') {
    game.practiceLocale = Localizations.localeOf(context);
  }
  game._switch(choice);
}

class _LocalHome extends ConsumerWidget {
  const _LocalHome(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final game = ref.watch(_playground);
    if (game == null) return child;
    if (game.widget.events69 case final events?) {
      ref.listen(liveProvider, events.update);
    }
    final s = ref.watch(liveProvider);
    final c = Theme.of(context).colorScheme;
    final narrow =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(14) > 17;
    return Material(
      color: c.surface,
      child: Column(
        children: [
          Material(
            color: Color.alphaBlend(
              c.primary.withValues(alpha: .09),
              c.surface,
            ),
            child: SafeArea(
              bottom: false,
              child: InkWell(
                key: const ValueKey('local-picker'),
                onTap: s.busy || s.recoveryCode != null
                    ? null
                    : () => _pickLocal(context, ref),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      if (s.me case final me?)
                        PersonaAvatar(index: me.avatar, size: 36)
                      else
                        const SizedBox(
                          width: 36,
                          height: 36,
                          child: CharacterScene.listen(),
                        ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('مجتمع محلي'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.primary,
                                fontSize: 14,
                                height: 1.4,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (!narrow || s.me != null)
                              Text(
                                s.me?.name ??
                                    context.tr(
                                      'مفيش نشر أو إرسال برا التجربة.',
                                    ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.onSurface,
                                  fontSize: 14,
                                  height: 1.4,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (s.recoveryCode == null) ...[
                        const SizedBox(width: 12),
                        Flexible(
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: Text(
                              context.tr('بدّل الشخصية'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.primary,
                                fontSize: 14,
                                height: 1.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(
                          Icons.expand_more_rounded,
                          color: c.primary,
                          size: 21,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _LocalMenu extends StatelessWidget {
  const _LocalMenu(this.game);
  final _PlaygroundState game;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final w = game.world;
    final me = w.viewer;
    final muted = TextStyle(
      color: c.onSurfaceVariant,
      height: 1.6,
      fontSize: 14,
    );
    final order = [...w.examples]
      ..sort((a, b) {
        int rank(String id) => id == me
            ? 0
            : w.mutual(me, id)
            ? 1
            : 2;
        return rank(a).compareTo(rank(b));
      });
    Widget pick(String id) {
      final member = Member.fromJson(w.members[id]!);
      final current = id == me;
      final secondary = current
          ? context.tr('أنت')
          : w.mutual(me, id)
          ? context.tr('بتتابعوا بعض')
          : context.tr('شخصية تجريبية');
      return Material(
        color: current ? c.primaryContainer : c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          key: ValueKey('local-person-$id'),
          borderRadius: BorderRadius.circular(18),
          onTap: () => closePage<String>(context, current ? null : id),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            child: Row(
              children: [
                PersonaAvatar(index: member.avatar, size: 42),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.5,
                          color: current ? c.onPrimaryContainer : c.onSurface,
                        ),
                      ),
                      Text(
                        secondary,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: current
                              ? c.onPrimaryContainer
                              : c.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (current)
                  Icon(Icons.check_circle_rounded, color: c.primary, size: 18),
              ],
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('جرّب بشخصية تانية'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => closePage<String>(context),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: context.tr('إغلاق'),
                ),
              ],
            ),
            Text(
              context.tr(
                'اختار شخصية وردّ على نفسك أو جرّب الرسائل بين شخصيتين بيتابعوا بعض.',
              ),
              style: muted,
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (ctx, box) {
                final one =
                    box.maxWidth < 336 ||
                    MediaQuery.textScalerOf(ctx).scale(14) > 16;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final id in order)
                      SizedBox(
                        width: one ? box.maxWidth : (box.maxWidth - 8) / 2,
                        child: pick(id),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            Text(
              context.tr(
                'كل اللي بتكتبه هنا بيفضل في التبويب ده. أي حد بيستخدمه يقدر يبدّل بين الشخصيات ويشوف رسايلها.',
              ),
              style: muted,
            ),
            if (game.temporary)
              Text(
                context.tr(
                  'التجربة مؤقتة. لو قفلتها أو حدّثت الصفحة هتبدأ من جديد.',
                ),
                style: muted,
              ),
            const Divider(height: 24),
            ListTile(
              key: const ValueKey('local-auth'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.key_rounded),
              title: Text(context.tr('حساب محلي بكلمة سر')),
              subtitle: Text(
                context.tr(
                  'جرّب التسجيل والدخول واستعادة كلمة السر من غير ما تستخدم بياناتك الحقيقية.',
                ),
              ),
              onTap: () => closePage(context, 'auth'),
            ),
            if (game.widget.events69 == null)
              ListTile(
                key: const ValueKey('local-dual69'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.vertical_split_outlined),
                title: Text(context.tr('جرّب حسابين مع بعض')),
                subtitle: Text(
                  context.tr(
                    'جلستين في مجتمع مؤقت منفصل. كل اللي فيه بيتمسح عند الخروج منه.',
                  ),
                ),
                onTap: () => closePage(context, 'dual'),
              ),
            if (game.widget.events69 == null)
              ListTile(
                key: const ValueKey('local-classic'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.forum_outlined),
                title: Text(context.tr('المواقف والجولات')),
                onTap: () => closePage(context, 'classic'),
              ),
            if (game.widget.hosted)
              FilledButton.tonal(
                key: const ValueKey('local-public'),
                onPressed: () => closePage(context, 'public'),
                child: Text(context.tr('افتح المجتمع الحقيقي')),
              ),
            if (game.widget.events69 == null)
              TextButton(
                key: const ValueKey('local-reset'),
                onPressed: () => closePage(context, 'reset'),
                child: Text(
                  context.tr('ابدأ من جديد'),
                  style: TextStyle(color: c.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> _copyLocal(
  BuildContext context,
  _PlaygroundState game,
  String kind,
  String id,
) async {
  final w = game.world;
  final viewer = w.viewer;
  if (kind != 'post') {
    notice(context, context.tr('الشخصية دي محلية ومفيش رابط عام ليها.'));
    return;
  }
  if (!w.visible(viewer, id)) return;
  final body = w.posts[id]!['body'] as String;
  final copy = await showPageDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(ctx.tr('مشاركة محلية')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              ctx.tr(
                'انسخ الكلام نفسه. روابط التجربة مش متاحة في المجتمع الحقيقي.',
              ),
            ),
            const SizedBox(height: 12),
            SelectableText(body),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => closePage(ctx, false),
          child: Text(ctx.tr('إغلاق')),
        ),
        FilledButton(
          onPressed: () => closePage(ctx, true),
          child: Text(ctx.tr('انسخ الكلام')),
        ),
      ],
    ),
  );
  if (context.mounted &&
      copy == true &&
      w.viewer == viewer &&
      w.visible(viewer, id) &&
      w.posts[id]?['body'] == body) {
    try {
      await Clipboard.setData(ClipboardData(text: body));
      if (context.mounted) notice(context, context.tr('اتنسخ الكلام.'));
    } catch (_) {
      if (context.mounted) notice(context, context.tr('تعذّر النسخ.'));
    }
  }
}
