part of 'network.dart';

// Private text is never copied into a feed, a local draft or a persistent
// provider. A screen can issue requests only for the actor it opened with.
Future<Json> _directRequest(
  WidgetRef ref,
  String viewer, {
  String? member,
  int? before,
  Json? write,
}) async {
  if (write?['op'] == 'send' &&
      (write!.containsKey('body') || write['box'] is! String)) {
    throw const CommunityError('gh_vault');
  }
  final client = ref.read(liveHttpProvider);
  final uri = Uri.base.resolve('/api/direct');
  final headers = <String, String>{
    'X-Ghareeb': '1',
    'X-Ghareeb-Viewer': viewer,
    if (member != null) 'X-Ghareeb-Peer': member,
    if (before != null) 'X-Ghareeb-Before': '$before',
    if (write != null) 'Content-Type': 'application/json; charset=utf-8',
  };
  final response =
      await (write == null
              ? client.get(uri, headers: headers)
              : client.post(
                  uri,
                  headers: headers,
                  body: jsonEncode({
                    ...write,
                    'viewer': viewer,
                    'member': member,
                  }),
                ))
          .timeout(const Duration(seconds: 12));
  final json = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
  if (response.statusCode != 200) {
    throw CommunityError(json['error'] as String? ?? 'gh_unavailable');
  }
  if (write == null) {
    if (json['viewer'] != viewer ||
        (member != null && json['member'] != member)) {
      throw const CommunityError('gh_session');
    }
  } else if (json['ok'] != true) {
    throw const CommunityError('gh_unavailable');
  }
  return json;
}

abstract class _DirectState<W extends ConsumerStatefulWidget>
    extends ConsumerState<W>
    with WidgetsBindingObserver {
  String? get peer;
  bool writing = false;
  late final String? viewer;
  late final Timer _timer;
  LocalEvents69? _events;
  VoidCallback? _stopPulse;
  bool _pendingSync = false;
  void _sync69() {
    if (!current) return;
    if (writing || loading) {
      _pendingSync = true;
    } else {
      _pendingSync = false;
      unawaited(load(page: before));
    }
  }

  void _flushSync() {
    if (_pendingSync && !writing && !loading && current) _sync69();
  }

  bool stopped = false;
  bool loading = false;
  bool unavailable = false;
  bool inBackground = false;
  int epoch = 0;
  Json? data;
  int? before;

  @override
  void initState() {
    super.initState();
    viewer = ref.read(liveProvider).me?.id;
    _events = ref.read(_playground)?.widget.events69;
    _events?.addListener(_sync69);
    if (ref.read(_playground) == null && _readCommunity72(ref)) {
      _stopPulse = _watchPulse72(ref, _sync69);
    }
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    inBackground = lifecycle != null && lifecycle != AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    // The live stream reports new messages. Ask often only without it.
    _timer = Timer.periodic(Duration(seconds: peer == null ? 12 : 5), (timer) {
      final live = ref.read(liveProvider.notifier)._pulse.live;
      if (live && timer.tick % 6 != 0) return;
      if (!loading && !writing && current) unawaited(load(page: before));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (current) unawaited(load());
    });
  }

  @override
  void dispose() {
    _stopPulse?.call();
    _events?.removeListener(_sync69);
    _timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final hide = state != AppLifecycleState.resumed;
    if (!mounted || hide == inBackground) return;
    setState(() {
      inBackground = hide;
      if (hide) {
        epoch++;
        loading = false;
        data = null;
      }
    });
    if (!hide && current) unawaited(load());
  }

  bool valid(LiveState state) =>
      !stopped &&
      viewer != null &&
      state.me?.id == viewer &&
      (peer == null ||
          (state.talksTo(peer!) &&
              state.board?.members.containsKey(peer) == true));

  bool get current =>
      mounted &&
      !inBackground &&
      valid(ref.read(liveProvider)) &&
      canOpenPage(context);

  void retire() {
    stopped = true;
    epoch++;
    data = null;
    loading = false;
  }

  LiveState watch() {
    ref.listen(liveProvider, (_, next) {
      if (!stopped && !valid(next)) retire();
    });
    return ref.watch(liveProvider);
  }

  Future<Json> prepare(Json snapshot) async => snapshot;
  void received(Json snapshot) {}

  Future<void> load({int? page}) async {
    if (!current) return;
    final serial = ++epoch;
    loading = true;
    try {
      final result = await _directRequest(
        ref,
        viewer!,
        member: peer,
        before: page,
      );
      if (!mounted || epoch != serial || !valid(ref.read(liveProvider))) return;
      final prepared = await prepare(result);
      if (!mounted || epoch != serial || !valid(ref.read(liveProvider))) return;
      setState(() {
        before = page;
        data = prepared;
        unavailable = false;
      });
      if (current) received(prepared);
    } catch (e) {
      if (!mounted || epoch != serial) return;
      setState(() {
        data = null;
        unavailable = true;
        if (_directDenied(e)) retire();
      });
    } finally {
      if (mounted && epoch == serial) {
        loading = false;
        _flushSync();
      }
    }
  }

  Widget status() {
    if (stopped) {
      return Center(child: Text(context.tr('المحادثة مش متاحة حاليًا.')));
    }
    if (!unavailable) return const Center(child: CircularProgressIndicator());
    return Center(
      child: TextButton.icon(
        onPressed: load,
        icon: const Icon(Icons.refresh_rounded),
        label: Text(context.tr('إعادة المحاولة')),
      ),
    );
  }
}

bool _directDenied(Object e) =>
    e is CommunityError &&
    const {
      'gh_session',
      'gh_login',
      'gh_forbidden',
      'gh_suspended',
    }.contains(e.code);

class _LiveInbox extends ConsumerStatefulWidget {
  const _LiveInbox();
  @override
  ConsumerState<_LiveInbox> createState() => _LiveInboxState();
}

class _LiveInboxState extends _DirectState<_LiveInbox> {
  @override
  String? get peer => null;
  @override
  Widget build(BuildContext context) {
    final state = watch();
    if (!valid(state)) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final summary = <String, Json>{
      for (final entry
          in (data?['conversations'] as List<dynamic>? ?? const <dynamic>[])
              .cast<Json>())
        entry['member'] as String: entry,
    };
    final ids = {...summary.keys, ...state.mutual, ...state.talks90}
        .where(
          (id) => state.talksTo(id) && state.board!.members.containsKey(id),
        )
        .toList();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740),
        child: RefreshIndicator(
          onRefresh: load,
          child: ListView.builder(
            key: const ValueKey('live-inbox'),
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: 1 + ids.length,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            itemBuilder: (context, i) {
              if (i == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.tr('محادثاتك'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          onPressed: load,
                          tooltip: context.tr('تحديث المحادثة'),
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                    if (_meetOn88(ref))
                      _HelloDoor90(
                        back: () async {
                          if (current) await load();
                        },
                      ),
                    if (_groupsOn87(ref))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14, top: 4),
                        child: _GroupsDoor87(
                          back: () async {
                            if (current) await load();
                          },
                        ),
                      )
                    else if (_readCommunity72(ref))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12, top: 4),
                        child: FilledButton.tonalIcon(
                          key: const ValueKey('chat-groups'),
                          onPressed: () async {
                            if (!current) return;
                            await _openTies67(context, rooms: true);
                            if (current) await load();
                          },
                          icon: const SizedBox(
                            width: 44,
                            height: 32,
                            child: CharacterScene.invite(),
                          ),
                          label: Text(
                            context.tr('المجموعات والمشاركات الخاصة'),
                          ),
                        ),
                      ),
                    if (ids.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 22),
                        child: SizedBox(
                          height: 110,
                          child: CharacterScene.invite(),
                        ),
                      ),
                    Text(
                      _chatRule90(context, ref),
                      textAlign: ids.isEmpty
                          ? TextAlign.center
                          : TextAlign.start,
                      style: TextStyle(
                        color: c.onSurfaceVariant,
                        height: 1.7,
                        fontSize: 16,
                      ),
                    ),
                    if (ids.isEmpty)
                      Center(
                        child: TextButton.icon(
                          key: const ValueKey('live-inbox-share'),
                          onPressed: () {
                            if (current) _shareMember(context, viewer!);
                          },
                          icon: const Icon(Icons.link_rounded),
                          label: Text(context.tr('شارك رابط شخصيتي')),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      ref.read(_playground) == null
                          ? context.tr('الرسائل مشفّرة من طرف لطرف.')
                          : context.tr(
                              'الرسائل هنا للتجربة بس. اللي بيبدّل للشخصية التانية يقدر يقرأها.',
                            ),
                      textAlign: ids.isEmpty
                          ? TextAlign.center
                          : TextAlign.start,
                      style: TextStyle(color: c.onSurfaceVariant, height: 1.5),
                    ),
                    if (unavailable)
                      Text(
                        context.tr('تعذّر الاتصال. راجع اتصالك وحاول من جديد.'),
                      ),
                    const SizedBox(height: 12),
                  ],
                );
              }
              final id = ids[i - 1];
              final member = state.board!.members[id]!;
              final unread = summary[id]?['unread'] == true;
              final raw = summary[id]?['lastAt'] as String?;
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                color: unread ? c.primaryContainer : c.surface,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  key: ValueKey('live-direct-$id'),
                  leading: Badge(
                    isLabelVisible: unread,
                    backgroundColor: c.primary,
                    largeSize: 10,
                    smallSize: 10,
                    child: PersonaAvatar(index: member.avatar, size: 44),
                  ),
                  title: Text(
                    member.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    unread
                        ? context.tr('رسائل جديدة')
                        : raw == null
                        ? context.tr('اكتب أول رسالة')
                        : _age(context, DateTime.parse(raw)),
                    style: unread
                        ? TextStyle(
                            fontWeight: FontWeight.bold,
                            color: c.onPrimaryContainer,
                          )
                        : null,
                  ),
                  onTap: () async {
                    if (!current || !ref.read(liveProvider).talksTo(id)) {
                      return;
                    }
                    await _chat(context, id);
                    if (current) await load();
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LiveChat extends ConsumerStatefulWidget {
  const _LiveChat({required this.memberId});
  final String memberId;
  @override
  ConsumerState<_LiveChat> createState() => _LiveChatState();
}

class _LiveChatState extends _DirectState<_LiveChat> {
  @override
  String get peer => widget.memberId;
  final text = TextEditingController();
  final list = ScrollController();
  final _viewport = GlobalKey();
  final _unreadText = GlobalKey();
  String? _confirmed;
  bool _ackInFlight = false;
  String? pendingId;
  String? pendingBody;
  Json? _sealed;
  String? _contact;
  bool _keyChanged = false;
  String? _channel;
  String? _replyId;
  final _metSeen90 = <Object?>{};

  bool get _extended => _readCommunity72(ref);

  /// Open because the two answered each other, not because of a follow.
  bool get _onlyTalk =>
      !ref.read(liveProvider).mutual.contains(peer) &&
      ref.read(liveProvider).talks90.contains(peer);
  bool get _paused => _extended && data?['paused'] == true;
  DateTime? _lastActive;
  DateTime? _lastTyping;

  // The sender's draft stays local. Send only two expiring booleans while
  // this route is foregrounded and the member explicitly opts in.
  Future<void> _presence({bool typing = false, bool leave = false}) async {
    if (!mounted || data?['sharePresence'] != true || _paused) return;
    if (leave) {
      // The route may already be off the stack when a pop succeeds.
      if (_lastActive == null || !valid(ref.read(liveProvider))) return;
    } else if (!current) {
      return;
    }
    final now = DateTime.now();
    final previous = typing ? _lastTyping : _lastActive;
    if (!leave &&
        previous != null &&
        now.difference(previous) < Duration(seconds: typing ? 3 : 18)) {
      return;
    }
    _lastActive = leave ? null : now;
    _lastTyping = typing && !leave ? now : null;
    try {
      await _directRequest(
        ref,
        viewer!,
        member: peer,
        write: {
          'op': 'signal',
          'channel': data!['channel'],
          'enabled': !leave,
          'typing': typing && !leave,
        },
      );
    } on Object {
      // Optional and transient. Never retry a stale presence signal.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !inBackground) {
      unawaited(_presence(leave: true));
    }
    super.didChangeAppLifecycleState(state);
  }

  Json? _visibleMessage(String id) {
    final messages = data?['messages'] as List?;
    return messages
        ?.whereType<Json>()
        .where((msg) => msg['id'] == id && msg['locked'] != true)
        .firstOrNull;
  }

  void _setReply(String? id) {
    if (!current || writing || _replyId == id) return;
    if (id != null && (_paused || _visibleMessage(id) == null)) return;
    setState(() {
      _replyId = id;
      pendingBody = pendingId = null;
      _sealed = null;
    });
  }

  // Only retain authenticated text for the currently visible page. A failed
  // verification never falls back to plaintext and never advances receipts.
  @override
  Future<Json> prepare(Json snapshot) async {
    final key = snapshot['pub'];
    final channel = snapshot['channel'];
    if (key is! String || channel is! String) {
      throw const CommunityError('gh_vault');
    }
    if (_extended && _channel != null && _channel != channel) {
      throw const CommunityError('gh_forbidden');
    }
    _channel = channel;
    if (_contact != null && _contact != key) {
      _keyChanged = true;
      throw const CommunityError('gh_vault');
    }
    _contact = key;
    final controller = ref.read(liveProvider.notifier);
    final previous = data;
    final cached = <String, Json>{
      if (previous != null && previous['channel'] == channel)
        for (final msg in (previous['messages'] as List).cast<Json>())
          if (msg['locked'] != true) msg['id'] as String: msg,
    };
    final messages = await Future.wait(
      (snapshot['messages'] as List).cast<Json>().map((item) async {
        final prior = cached[item['id']];
        final mine = item['mine'] == true;
        if (prior != null &&
            prior['box'] == item['box'] &&
            prior['mine'] == mine) {
          return <String, dynamic>{...item, 'body': prior['body']};
        }
        try {
          final opened = await controller.crypt({
            'op': 'open',
            'peer': key,
            'channel': channel,
            'id': item['id'],
            'sender': mine ? viewer : peer,
            'recipient': mine ? peer : viewer,
            'box': item['box'],
          });
          return <String, dynamic>{...item, 'body': opened['body'] as String};
        } catch (_) {
          return <String, dynamic>{
            ...item,
            'body': tr('تعذّر فتح الرسالة المشفّرة.'),
            'locked': true,
          };
        }
      }),
    );
    return {...snapshot, 'messages': messages};
  }

  Future<void> verifyContact() async {
    if (!current || data == null) return;
    final key = data!['pub'];
    try {
      final proof = await ref.read(liveProvider.notifier).crypt({
        'op': 'fingerprint',
        'peer': key,
      });
      if (!mounted || !current || data?['pub'] != key) return;
      await showPageDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(dialog.tr('بصمة المحادثة')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                dialog.tr(
                  'قارنوا البصمة دي من خلال وسيلة تانية موثوقة. لو اختلفت، وقفوا المحادثة.',
                ),
              ),
              const SizedBox(height: 16),
              SelectableText(
                proof['fingerprint'] as String,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 16,
                  height: 1.7,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                ref.read(_playground) != null
                    ? dialog.tr('مفيش نشر أو إرسال برا التجربة.')
                    : dialog.tr(
                        'محتوى الرسائل مشفّر على جهازك. الخادم بيحتفظ ببيانات الإرسال والقراءة.',
                      ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => closePage(dialog),
              child: Text(dialog.tr('إغلاق')),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted && current) {
        notice(
          context,
          context.tr('تعذّر تأمين المحادثة. سجّل الدخول من جديد.'),
        );
      }
    }
  }

  @override
  void dispose() {
    text.dispose();
    list.dispose();
    super.dispose();
  }

  @override
  void retire() {
    super.retire();
    text.clear();
    _sealed = null;
    pendingBody = pendingId = null;
    _confirmed = null;
    _replyId = null;
  }

  String? get _latestUnread {
    if (data == null) return null;
    if ((data!['messages'] as List).cast<Json>().any(
      (m) => m['unread'] == true && m['locked'] == true,
    )) {
      return null;
    }
    final newest = (data!['messages'] as List<dynamic>)
        .cast<Json>()
        .where((m) => m['mine'] != true && m['unread'] == true)
        .firstOrNull;
    return newest?['id'] as String?;
  }

  @override
  void received(Json snapshot) {
    if (snapshot['opening'] case final Json opening) unawaited(_met(opening));
    if (snapshot['sharePresence'] == true && !_paused) {
      unawaited(_presence());
    } else {
      _lastActive = _lastTyping = null;
    }
    // A successful HTTP request alone does not mean the message was shown.
    // A route, lifecycle or scrolling transition can occur before first paint.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(data, snapshot)) _readVisible();
    });
  }

  /// The first answer is read here as well, not only on the meeting's page.
  Future<void> _met(Json opening) async {
    if (opening['fresh'] != true || !_metSeen90.add(opening['meet'])) return;
    try {
      await ref.read(_meetProvider88.notifier).ask({
        'op': 'one',
        'meet': opening['meet'],
      });
      if (mounted) await ref.read(liveProvider.notifier)._look();
    } on Object {
      // The mark stays until the next visit.
      _metSeen90.remove(opening['meet']);
    }
  }

  void _readVisible() {
    if (!current ||
        writing ||
        _ackInFlight ||
        !list.hasClients ||
        list.position.isScrollingNotifier.value) {
      return;
    }
    final id = _latestUnread;
    if (id == null || id == _confirmed) return;
    final frame = _viewport.currentContext?.findRenderObject();
    final body = _unreadText.currentContext?.findRenderObject();
    if (frame is! RenderBox ||
        body is! RenderBox ||
        !frame.attached ||
        !body.attached ||
        !frame.hasSize ||
        !body.hasSize) {
      return;
    }
    final bounds = frame.localToGlobal(Offset.zero) & frame.size;
    final textRect = body.localToGlobal(Offset.zero) & body.size;
    final visible = textRect.intersect(bounds);
    if (visible.isEmpty ||
        visible.height < math.min(body.size.height * .65, 44.0)) {
      return;
    }
    unawaited(_acknowledge(id));
  }

  Future<void> _acknowledge(String id) async {
    if (!current) return;
    _ackInFlight = true;
    try {
      await _directRequest(
        ref,
        viewer!,
        member: peer,
        write: {'op': 'seen', 'id': id},
      );
      if (!mounted || !valid(ref.read(liveProvider))) return;
      _confirmed = id;
      if (!inBackground) await ref.read(liveProvider.notifier).refresh();
    } catch (e) {
      // A second device may have read the same message. There is no need
      // to retry manually; the inbox reads the authoritative state.
      if (mounted && _directDenied(e)) setState(retire);
    } finally {
      _ackInFlight = false;
    }
  }

  Future<void> write(Json action) async {
    if (!current || writing) return;
    epoch++;
    loading = false;
    final typed = text.text;
    setState(() => writing = true);
    try {
      var envelope = action;
      if (action['op'] == 'send') {
        final contact = data!['pub'];
        final channel = data!['channel'];
        final saved = _sealed;
        if (saved != null &&
            saved['channel'] == channel &&
            saved['id'] == action['id']) {
          envelope = saved;
        } else {
          final sealed = await ref.read(liveProvider.notifier).crypt({
            'op': 'seal',
            'peer': contact,
            'channel': channel,
            'id': action['id'],
            'sender': viewer,
            'recipient': peer,
            'body': action['body'],
          });
          if (!current ||
              data?['channel'] != channel ||
              data?['pub'] != contact) {
            return;
          }
          envelope = {
            'op': 'send',
            'id': action['id'],
            'box': sealed['box'],
            'channel': channel,
            if (_extended && action['replyTo'] != null)
              'replyTo': action['replyTo'],
          };
          _sealed = envelope;
        }
      }
      await _directRequest(ref, viewer!, member: peer, write: envelope);
      if (!mounted || !valid(ref.read(liveProvider))) return;
      if (action['op'] == 'send') {
        if (_lastTyping != null) {
          _lastActive = null;
          unawaited(_presence());
        }
        // The field stays open while a message is on its way. Switching it to
        // read-only and back made the browser engine throw when a screen
        // reader was on. Words typed meanwhile belong to the next message.
        text.text = text.text.startsWith(typed)
            ? text.text.substring(typed.length).trimLeft()
            : text.text;
        _sealed = null;
        pendingId = pendingBody = null;
        _replyId = null;
        if (list.hasClients) list.jumpTo(0);
      }
      if (current && action['op'] == 'report') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ref.read(_playground) == null
                  ? context.tr('اتسجّل البلاغ للمراجعة.')
                  : context.tr('البلاغ هنا تجريبي وبيخفي الرسالة عندك بس.'),
            ),
          ),
        );
      }
      if (current) await load(page: action['op'] == 'send' ? null : before);
    } catch (e) {
      if (!mounted) return;
      if (_directDenied(e)) {
        setState(retire);
      } else if (current) {
        final message = e is CommunityError && e.code == 'gh_vault'
            ? context.tr('تعذّر تأمين المحادثة. سجّل الدخول من جديد.')
            : e is CommunityError && e.code == 'gh_dm_pause'
            ? context.tr('المحادثة في استراحة دلوقتي.')
            : e is CommunityError && e.code == 'gh_missing'
            ? context.tr('الرسالة دي مبقتش متاحة.')
            : e is CommunityError && e.code == 'gh_limit'
            ? context.tr('متاح ٣٠ رسالة كل ١٠ دقايق. جرّب لاحقًا.')
            : e is CommunityError &&
                  [
                    'gh_abuse',
                    'gh_contact',
                    'gh_invalid',
                    'gh_paused',
                    'gh_slow',
                  ].contains(e.code)
            ? errorText(e)
            : context.tr('تعذّر الاتصال. راجع اتصالك وحاول من جديد.');
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
        if (e is CommunityError &&
            const {'gh_dm_pause', 'gh_missing'}.contains(e.code)) {
          await load(page: before);
        }
      }
    } finally {
      if (mounted) {
        setState(() => writing = false);
        _flushSync();
      }
    }
  }

  Future<void> send() async {
    if (!current || writing || text.text.trim().isEmpty || _paused) return;
    late final String body;
    try {
      body = screenDemoText(text.text);
    } on CommunityError catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errorText(e))));
      return;
    }
    if (body != pendingBody) {
      pendingBody = body;
      pendingId = _newId();
    }
    await write({
      'op': 'send',
      'id': pendingId,
      'body': body,
      if (_extended && _replyId != null) 'replyTo': _replyId,
    });
  }

  Future<void> moderate(Json message) async {
    if (!current || writing) return;
    final mine = message['mine'] == true;
    final id = message['id'] as String;
    if (!mine && _extended && ref.read(_playground) == null) {
      final channel = data!['channel'], key = data!['pub'];
      final at = DateTime.parse(message['createdAt'] as String);
      final history =
          (data!['messages'] as List)
              .cast<Json>()
              .where(
                (m) =>
                    m['id'] == id ||
                    DateTime.parse(m['createdAt'] as String).isBefore(at),
              )
              .toList()
            ..sort(
              (a, b) => (a['createdAt'] as String).compareTo(
                b['createdAt'] as String,
              ),
            );
      final mineIds = {
        for (final m in history)
          if (m['mine'] == true) m['id'],
      };
      final controller = ref.read(liveProvider.notifier);
      final ok = await _reportPrivate75(
        context,
        ref,
        message,
        peer,
        before: [
          for (final m in history)
            {
              'id': m['id'],
              'who': m['mine'] == true ? 'reporter' : 'reported',
              'text': m['body'],
              'at': m['createdAt'],
              if (m['locked'] == true) 'locked': true,
              if (m['id'] == id) 'hit': true,
            },
        ],
        reveal: (item) => controller.crypt({
          'op': 'reveal',
          'peer': key,
          'channel': channel,
          'id': item,
          'sender': mineIds.contains(item) ? viewer : peer,
          'recipient': mineIds.contains(item) ? peer : viewer,
        }),
      );
      if (ok && current) await load(page: before);
      return;
    }
    final choice = await showPageDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(
          mine
              ? dialog.tr('حذف الرسالة من المحادثة؟')
              : dialog.tr('إبلاغ عن الرسالة'),
        ),
        content: mine
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    dialog.tr(
                      'البلاغ بيشمل رقم الرسالة والسبب بس. محتوى الرسالة بيفضل مشفّر.',
                    ),
                  ),
                  for (final reason in [
                    ('abuse', dialog.tr('إساءة')),
                    ('privacy', dialog.tr('معلومات شخصية')),
                    ('spam', dialog.tr('إزعاج')),
                  ])
                    ListTile(
                      title: Text(reason.$2),
                      onTap: () => closePage(dialog, reason.$1),
                    ),
                ],
              ),
        actions: [
          TextButton(
            onPressed: () => closePage<String>(dialog),
            child: Text(dialog.tr('إلغاء')),
          ),
          if (mine)
            FilledButton(
              onPressed: () => closePage(dialog, 'withdraw'),
              child: Text(dialog.tr('حذف')),
            ),
        ],
      ),
    );
    if (choice == null || !current) return;
    await write({
      'op': mine ? 'withdraw' : 'report',
      'id': id,
      if (!mine) 'reason': choice,
    });
  }

  Future<void> _chatSettings() async {
    if (!_extended || !current || writing || data == null) return;
    final channel = data!['channel'];
    final readable = data!['receipts'] == true;
    final stoppedHere = data!['pausedByMe'] == true;
    final presence = data!['sharePresence'];
    final result = await showPageSheet<String>(
      context: context,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (dialog) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                dialog.tr('خصوصية المحادثة'),
                style: Theme.of(dialog).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (presence is bool)
                SwitchListTile(
                  key: const ValueKey('chat-presence'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(dialog.tr('مشاركة الحضور والكتابة')),
                  subtitle: Text(
                    dialog.tr(
                      'لو فعّلتوها إنتوا الاتنين، كل واحد هيشوف لما التاني يفتح المحادثة دي أو يكتب فيها.',
                    ),
                  ),
                  value: presence,
                  onChanged: (_) => closePage(dialog, 'presence'),
                )
              else
                Text(
                  dialog.tr(
                    'حالة اتصالك مش بتظهر. الاختيارات دي للمحادثة دي بس.',
                  ),
                ),
              const SizedBox(height: 8),
              SwitchListTile(
                key: const ValueKey('chat-receipts'),
                contentPadding: EdgeInsets.zero,
                title: Text(dialog.tr('إظهار إنّي قريت')),
                subtitle: Text(
                  dialog.tr(
                    'لو قفلتها، اللي قريته في الوقت ده هيفضل خاص حتى لو شغّلتها تاني.',
                  ),
                ),
                value: readable,
                onChanged: (_) => closePage(dialog, 'receipts'),
              ),
              const Divider(),
              if (_onlyTalk)
                ListTile(
                  key: const ValueKey('chat-leave90'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.logout_rounded),
                  title: Text(dialog.tr('اقفل المحادثة')),
                  subtitle: Text(
                    dialog.tr('إنتوا مش متابعين بعض، فمش هترجع بعد ما تقفلها.'),
                  ),
                  onTap: () => closePage(dialog, 'leave'),
                ),
              ListTile(
                key: const ValueKey('chat-pause'),
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  stoppedHere
                      ? Icons.play_circle_outline
                      : Icons.pause_circle_outline,
                ),
                title: Text(
                  stoppedHere
                      ? dialog.tr('أنهي استراحتي')
                      : dialog.tr('استراحة لمدة ساعة'),
                ),
                subtitle: Text(
                  dialog.tr(
                    'الرسائل والتفاعلات بتقف للطرفين لحد ما تخلص الاستراحة. تقدر ترجع تقرأ الكلام في أي وقت.',
                  ),
                ),
                onTap: () => closePage(dialog, 'pause'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.refresh_rounded),
                title: Text(dialog.tr('تحديث المحادثة')),
                onTap: () => closePage(dialog, 'refresh'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || !current || result == null || data?['channel'] != channel) {
      return;
    }
    if (result == 'leave') {
      await _leaveTalk90(context, ref, peer);
      return;
    }
    if (result == 'refresh') {
      await load();
      return;
    }
    await write({
      'op': result,
      'channel': channel,
      'enabled': switch (result) {
        'receipts' => !readable,
        'presence' => presence != true,
        _ => !stoppedHere,
      },
    });
  }

  Map<String, (int, String)> _careOptions(BuildContext context) => {
    'heard': (4, context.tr('سامعك')),
    'withYou': (2, context.tr('أنا جنبك')),
    'thanks': (0, context.tr('متشكر')),
    'warmth': (6, context.tr('فرّحتني')),
  };

  Future<void> _reactTo(Json message) async {
    if (!current || !_extended || writing || _paused || data == null) return;
    final channel = data!['channel'];
    final id = message['id'] as String;
    final currentReaction = message['care'];
    final choice = await showPageSheet<String>(
      context: context,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 490),
      builder: (dialog) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: Column(
            children: [
              Text(
                dialog.tr('تفاعلك بينكم بس'),
                style: Theme.of(dialog).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              for (final e in _careOptions(dialog).entries)
                ListTile(
                  key: ValueKey('chat-feel-${e.key}'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  selected: e.key == currentReaction,
                  selectedTileColor: Theme.of(
                    dialog,
                  ).colorScheme.primaryContainer,
                  leading: CharacterPose(
                    index: e.value.$1,
                    size: 40,
                    fallback: e.value.$2,
                  ),
                  title: Text(e.value.$2),
                  trailing: e.key == currentReaction
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => closePage(dialog, e.key),
                ),
              if (currentReaction != null)
                TextButton(
                  key: const ValueKey('chat-unreact'),
                  onPressed: () => closePage(dialog, 'remove'),
                  child: Text(dialog.tr('إزالة التفاعل')),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted ||
        choice == null ||
        !current ||
        _paused ||
        data?['channel'] != channel ||
        _visibleMessage(id) == null ||
        choice == currentReaction) {
      return;
    }
    await write({
      'op': 'care',
      'channel': channel,
      'id': id,
      'care': choice == 'remove' ? null : choice,
    });
  }

  // Resolve the excerpt from the current decrypted page every frame. Never
  // cache a quoted body in the draft, the envelope or preferences.
  Widget _replyPanel(String id, {Json? link}) {
    final target = _visibleMessage(id);
    final mine = target?['mine'] == true || link?['mine'] == true;
    final c = Theme.of(context).colorScheme;
    final editing = link == null;
    return Padding(
      padding: EdgeInsets.fromLTRB(editing ? 12 : 0, 2, editing ? 12 : 0, 6),
      child: Material(
        color: editing ? c.secondaryContainer : c.surface.withValues(alpha: .7),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey(editing ? 'chat-replying' : 'chat-reference-$id'),
          onTap: editing || writing
              ? null
              : () async {
                  if (!current || _replyId != null) return;
                  await load(page: link['before'] as int);
                  if (mounted && list.hasClients) list.jumpTo(0);
                },
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mine
                            ? context.tr('ردّ على رسالتك')
                            : context.tr('ردّ على رسالة'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: c.primary,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        target?['body'] as String? ??
                            (editing
                                ? context.tr('الرسالة مش ظاهرة حاليًا.')
                                : context.tr('افتح الرسالة الأصلية')),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: c.onSurface),
                      ),
                    ],
                  ),
                ),
              ),
              if (editing)
                IconButton(
                  key: const ValueKey('chat-clear-reply'),
                  tooltip: context.tr('إلغاء الردّ'),
                  onPressed: writing ? null : () => _setReply(null),
                  icon: const Icon(Icons.close_rounded),
                )
              else
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(Icons.open_in_new, size: 17),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget bubble(Json message, {required bool latestUnread}) {
    final mine = message['mine'] == true;
    final seen = message['seen'];
    final c = Theme.of(context).colorScheme;
    final foreground = mine ? c.onPrimaryContainer : c.onSurface;
    final id = message['id'] as String;
    final interactive = _extended && message['locked'] != true;
    final reaction = interactive
        ? _careOptions(context)[message['care']]
        : null;
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: .88,
        child: Container(
          key: ValueKey('live-message-${message['id']}'),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 2),
          decoration: BoxDecoration(
            color: mine ? c.primaryContainer : c.surface,
            border: Border.all(
              color: mine ? Colors.transparent : c.outlineVariant,
            ),
            borderRadius: BorderRadiusDirectional.only(
              topStart: Radius.circular(mine ? 18 : 4),
              topEnd: Radius.circular(mine ? 4 : 18),
              bottomStart: const Radius.circular(18),
              bottomEnd: const Radius.circular(18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (interactive && message['reply'] is Json)
                _replyPanel(
                  (message['reply'] as Json)['id'] as String,
                  link: message['reply'] as Json,
                ),
              _MessageWords(
                id: 'dm-$id',
                body: message['body'] as String,
                locked: message['locked'] == true,
                textKey: latestUnread ? _unreadText : null,
                style: TextStyle(fontSize: 16, height: 1.6, color: foreground),
              ),
              if (reaction != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    key: ValueKey('chat-reaction-$id'),
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        CharacterPose(
                          index: reaction.$1,
                          size: 25,
                          fallback: reaction.$2,
                        ),
                        Text(
                          reaction.$2,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: foreground,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _age(
                            context,
                            DateTime.parse(message['createdAt'] as String),
                          ),
                          style: TextStyle(fontSize: 13, color: foreground),
                        ),
                        if (mine && seen is bool)
                          Text(
                            seen
                                ? context.tr('تمت القراءة')
                                : context.tr('تم الإرسال'),
                            key: ValueKey('live-receipt-${message['id']}'),
                            style: TextStyle(
                              color: foreground,
                              fontSize: 13,
                              fontWeight: seen
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (interactive && !_paused) ...[
                    IconButton(
                      key: ValueKey('chat-reply-$id'),
                      onPressed: writing ? null : () => _setReply(id),
                      tooltip: context.tr('ردّ على رسالة'),
                      icon: Icon(
                        Icons.reply_rounded,
                        size: 20,
                        color: foreground,
                      ),
                    ),
                    if (!mine)
                      IconButton(
                        key: ValueKey('chat-react-$id'),
                        onPressed: writing ? null : () => _reactTo(message),
                        tooltip: context.tr('تفاعل'),
                        icon: Icon(
                          reaction == null
                              ? Icons.add_reaction_outlined
                              : Icons.add_reaction,
                          size: 20,
                          color: foreground,
                        ),
                      ),
                  ],
                  IconButton(
                    onPressed: writing ? null : () => moderate(message),
                    tooltip: mine
                        ? context.tr('حذف')
                        : context.tr('إبلاغ عن الرسالة'),
                    icon: Icon(
                      mine ? Icons.delete_outline_rounded : Icons.flag_outlined,
                      size: 19,
                      color: foreground,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget history() {
    if (_keyChanged) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            context.tr(
              'مفتاح الطرف التاني اتغيّر. اقفل المحادثة وراجع البصمة قبل ما تكمل.',
            ),
          ),
        ),
      );
    }
    if (data == null) return status();
    final messages = (data!['messages'] as List<dynamic>).cast<Json>();
    final older = data!['before'] as int?;
    final unreadId = _latestUnread;
    final opening = older == null ? data!['opening'] as Json? : null;
    return SizedBox.expand(
      key: _viewport,
      child: NotificationListener<ScrollEndNotification>(
        onNotification: (event) {
          if (event.depth == 0 && data != null) received(data!);
          return false;
        },
        child: ListView.builder(
          key: ValueKey(('live-history', before)),
          controller: list,
          reverse: true,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          itemCount: messages.length + 1,
          itemBuilder: (context, index) {
            if (index < messages.length) {
              final item = messages[index];
              return bubble(item, latestUnread: item['id'] == unreadId);
            }
            if (older != null) {
              return TextButton(
                onPressed: () => load(page: older),
                child: Text(context.tr('رسائل أقدم')),
              );
            }
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                children: [
                  if (opening != null) ...[
                    const _IntroNotice92(),
                    _Opening90(opening),
                    const Divider(height: 24),
                  ],
                  if (messages.isEmpty && opening == null)
                    const SizedBox(height: 80, child: CharacterScene.listen()),
                  Text(
                    ref.read(_playground) == null
                        ? context.tr(
                            'الرسائل مشفّرة من طرف لطرف. لو حد فيكم بلّغ، يقدر يشارك الكلام المُبلّغ عنه مع الإدارة.',
                          )
                        : context.tr(
                            'الرسائل هنا للتجربة بس. اللي بيبدّل للشخصية التانية يقدر يقرأها.',
                          ),
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    context.tr('متشاركش أسماء حقيقية أو بيانات تواصل.'),
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    _onlyTalk
                        ? context.tr('تقدر تقفل المحادثة من إعداداتها.')
                        : context.tr('إلغاء المتابعة أو الحظر بيقفل المحادثة.'),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = watch();
    final member = valid(state) ? state.board!.members[peer] : null;
    final c = Theme.of(context).colorScheme;
    final screen = Scaffold(
      key: const ValueKey('live-chat'),
      appBar: AppBar(
        titleSpacing: 0,
        title: member == null
            ? Text(context.tr('المحادثة'))
            : InkWell(
                onTap: () async {
                  unawaited(_presence(leave: true));
                  await _profile(context, peer, revealed: true);
                  if (current) unawaited(_presence());
                },
                child: Row(
                  children: [
                    PersonaAvatar(index: member.avatar, size: 38),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        member.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17),
                      ),
                    ),
                  ],
                ),
              ),
        actions: ifMember(member),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: member == null || stopped
                ? Center(child: Text(context.tr('المحادثة مش متاحة حاليًا.')))
                : Column(
                    children: [
                      if (!inBackground && data?['active'] == true && !_paused)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            data?['typing'] == true
                                ? context.tr('بيكتب دلوقتي…')
                                : context.tr('فاتح المحادثة دلوقتي'),
                            key: const ValueKey('chat-presence-label'),
                            style: TextStyle(
                              color: c.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      Expanded(child: history()),
                      if (before != null)
                        TextButton(
                          onPressed: load,
                          child: Text(context.tr('أحدث الرسائل')),
                        ),
                      if (!inBackground && _paused)
                        TextButton.icon(
                          onPressed: writing ? null : _chatSettings,
                          icon: const Icon(Icons.pause_circle_outline),
                          label: Text(
                            context.tr('المحادثة في استراحة دلوقتي.'),
                          ),
                        ),
                      if (!inBackground &&
                          !_paused &&
                          _extended &&
                          _replyId != null)
                        _replyPanel(_replyId!),
                      if (!inBackground && !_paused)
                        Material(
                          color: c.surface,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    key: const ValueKey('live-chat-body'),
                                    controller: text,
                                    onChanged: (value) {
                                      if (value.trim().isNotEmpty) {
                                        unawaited(_presence(typing: true));
                                      } else if (_lastTyping != null) {
                                        _lastActive = null;
                                        unawaited(_presence());
                                      }
                                    },
                                    minLines: 1,
                                    maxLines:
                                        MediaQuery.sizeOf(context).height < 580
                                        ? 1
                                        : 3,
                                    enableSuggestions: false,
                                    autocorrect: false,
                                    decoration: InputDecoration(
                                      hintText: context.tr('اكتب رسالة'),
                                      border: const OutlineInputBorder(),
                                    ),
                                    maxLength: 1200,
                                    buildCounter:
                                        (
                                          context, {
                                          required currentLength,
                                          required isFocused,
                                          maxLength,
                                        }) => null,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton.filled(
                                  key: const ValueKey('live-chat-send'),
                                  onPressed:
                                      writing || unavailable || data == null
                                      ? null
                                      : send,
                                  tooltip: context.tr('إرسال الرسالة'),
                                  icon: writing
                                      ? const SizedBox.square(
                                          dimension: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.send_rounded),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
    return PopScope<void>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) unawaited(_presence(leave: true));
      },
      child: screen,
    );
  }

  List<Widget> ifMember(Member? member) => [
    if (member != null) ...[
      IconButton(
        key: const ValueKey('live-verify-chat'),
        onPressed: data == null ? null : verifyContact,
        tooltip: context.tr('بصمة المحادثة'),
        icon: const Icon(Icons.lock_outline),
      ),
      if (_extended && data != null)
        IconButton(
          key: const ValueKey('chat-privacy'),
          onPressed: writing ? null : _chatSettings,
          tooltip: context.tr('خصوصية المحادثة'),
          icon: const Icon(Icons.tune_rounded),
        )
      else
        IconButton(
          onPressed: load,
          tooltip: context.tr('تحديث المحادثة'),
          icon: const Icon(Icons.refresh_rounded),
        ),
      _SafetyMenu(memberId: peer),
    ],
  ];
}
