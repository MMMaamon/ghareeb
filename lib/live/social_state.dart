part of 'network.dart';

/// A private thank-you is only meaningful while I still have the exact
/// reaction to this author's visible words. Never reuse someone else's alert.
bool _ownThanks(Community board, Json event) {
  if (event['kind'] != 'thanks') return true;
  final post = board.entries[event['post']];
  if (post == null ||
      post.authorId == board.me?.id ||
      post.authorId != event['actor'] ||
      event['effect'] == null) {
    return false;
  }
  final ref = post.parent == null
      ? ContentRef.post(post.id)
      : ContentRef.reply(post.id);
  return board.myImpacts[ref.key]?.name == event['effect'];
}

/// Public records never enter the offline trial store. Session lookup supplies
/// the authenticated request identity. The public member ID only guards stale tabs.
class LiveState {
  const LiveState({
    this.previousName,
    this.recoveryCode,
    this.loaded = false,
    this.signedIn = false,
    this.extended72 = false,
    this.board,
    this.busy = false,
    this.offline = false,
    this.error,
    this.picks = const [],
    this.pickSources = const {},
    this.following = const {},
    this.mutual = const {},
    this.talks90 = const {},
    this.saved = const {},
    this.later = const {},
    this.watched = const {},
    this.watch71 = const {},
    this.hasUnreadDirect = false,
    this.activity = const [],
    this.opinionInvites = const [],
    this.ties67 = const {},
    this.safety67 = const {},
    this.daily67 = const {},
    this.place69 = const {},
    this.post69 = const {},
    this.site83 = const {},
    this.look86 = const {},
    this.rooms87 = const {},
    this.meets88 = const {},
    this.history92,
    this.seenAt,
  });
  final String? previousName;
  final String? recoveryCode;
  final bool loaded, signedIn, busy, offline, extended72;
  final Community? board;
  final String? error;
  final Set<String> following, mutual, saved, watched, later;

  /// Strangers who met and answered each other. They can write privately
  /// without following one another.
  final Set<String> talks90;
  final bool hasUnreadDirect;
  final Map<String, Json> watch71;
  final List<Json> activity;
  final List<Json> opinionInvites;
  final Json ties67, safety67, daily67, place69, post69, site83, look86;

  /// What waits in open groups. It travels beside the feed and never moves it.
  final Json rooms87;

  /// First messages waiting for an answer, and answers not read yet.
  final Json meets88;
  final Json? history92;
  final List<StoryPick> picks;
  final Set<String> pickSources;
  final DateTime? seenAt;
  Member? get me => board?.me;
  static String receipt94(Json event) =>
      "${event['kind']}/${event['id']}/${event['created_at']}";
  bool unread(Json event) {
    if ((safety67['read94'] as List? ?? const []).contains(receipt94(event))) {
      return false;
    }
    if (!_notifyAllowed69(safety67, event['kind'])) return false;
    if (event['kind'] == 'branch71' && !_branchBadge71(watch71, event)) {
      return false;
    }
    final time = DateTime.tryParse(event['created_at'] as String? ?? '');
    return time != null && (seenAt == null || time.isAfter(seenAt!));
  }

  factory LiveState.fromJson(Json data) {
    if (data['signedIn'] != true) {
      return LiveState(
        loaded: true,
        previousName: data['previousName'] as String?,
      );
    }
    if (data['me'] == null) {
      return LiveState(
        loaded: true,
        signedIn: true,
        extended72: data['extended72'] == true,
      );
    }
    final board = Community.fromJson(data);
    final branches = _readWatch71(board, data['watch71']);
    final places = data['place69'] as Json? ?? const <String, dynamic>{};
    final watchedIds = (data['watched'] as List? ?? [])
        .whereType<String>()
        .toSet();
    Set<String> read(String key) =>
        Set.unmodifiable((data[key] as List? ?? []).whereType<String>());
    final mutual = read('mutual');
    final invitations = _opinionInvitations(
      board,
      mutual,
      data['opinionInvites'],
    );
    final received = {
      for (final invite in invitations)
        if (invite['member'] == board.me!.id) invite['id']: invite,
    };
    return LiveState(
      loaded: true,
      signedIn: true,
      extended72: data['extended72'] == true,
      opinionInvites: invitations,
      ties67: data['ties67'] as Json? ?? const {},
      safety67: data['safety67'] as Json? ?? const {},
      daily67: data['daily67'] as Json? ?? const {},
      place69: places,
      post69: data['post69'] as Json? ?? const {},
      site83: data['site83'] as Json? ?? const {},
      look86: data['look86'] as Json? ?? const {},
      rooms87: data['rooms'] as Json? ?? const {},
      meets88: data['meets'] as Json? ?? const {},
      history92: data['history92'] as Json?,
      board: board,
      picks: List.unmodifiable(
        (data['picks'] as List? ?? [])
            .whereType<Json>()
            .map(StoryPick.parse)
            .whereType<StoryPick>()
            .where(
              (p) =>
                  board.entries[p.post]?.authorId == p.author &&
                  board.members.containsKey(p.author),
            ),
      ),
      pickSources: Set.unmodifiable(
        read(
          'pickSources',
        ).where((id) => board.entries[id]?.authorId == board.me?.id),
      ),
      following: read('following'),
      saved: read('saved'),
      later: read('later'),
      watched: Set.unmodifiable(watchedIds),
      watch71: branches,
      hasUnreadDirect: data['hasUnreadDirect'] == true,
      mutual: mutual,
      talks90: read('talks'),
      activity: List.unmodifiable(
        _checkedActivity70(board, places, branches, data['activity']).where(
          (event) =>
              (event['kind'] != 'opinion' ||
                  _opinionEvent(event, received[event['id']])) &&
              _ownQuote(board, event) &&
              _ownThanks(board, event) &&
              _validCareActivity(board, event, watchedIds) &&
              _validGroundActivity(board, event, watchedIds) &&
              _validUnderstandingEvent(board, event, watchedIds) &&
              _validEffectNotice(board, event, watchedIds),
        ),
      ),
      seenAt: DateTime.tryParse(data['seenAt'] as String? ?? ''),
    );
  }
  LiveState status({
    bool busy = false,
    String? error,
    Json? rooms,
    Json? meets,
  }) => LiveState(
    previousName: previousName,
    recoveryCode: recoveryCode,
    loaded: loaded,
    signedIn: signedIn,
    extended72: extended72,
    board: board,
    picks: picks,
    pickSources: pickSources,
    following: following,
    saved: saved,
    later: later,
    watched: watched,
    watch71: watch71,
    hasUnreadDirect: hasUnreadDirect,
    mutual: mutual,
    talks90: talks90,
    activity: activity,
    opinionInvites: opinionInvites,
    ties67: ties67,
    safety67: safety67,
    daily67: daily67,
    place69: place69,
    post69: post69,
    site83: site83,
    look86: look86,
    rooms87: rooms ?? rooms87,
    meets88: meets ?? meets88,
    history92: history92,
    seenAt: seenAt,
    busy: busy,
    offline: error != null,
    error: error,
  );
}

final liveProvider = NotifierProvider<LiveController, LiveState>(
  LiveController.new,
);
final liveHttpProvider = Provider<http.Client>((ref) {
  final client = _AccountClient();
  ref.onDispose(client.close);
  return client;
});

class LiveController extends Notifier<LiveState> {
  Timer? _timer;
  late _Pulse72 _pulse;
  final _visit74 = _ForegroundVisit74();
  bool _visible = true;
  int _request = 0;

  /// The drawing to start with, once the new member has kept their code.
  int? _joinAs;
  bool _joining = false;

  String? get _signedMember86 =>
      ref.mounted && ref.read(_playground) == null ? state.me?.id : null;

  /// What the server last sent, in its own words. While it still holds, the
  /// server answers with one short line instead of the whole community.
  String? _tide;
  final _archives92 = <Object, Json>{};
  Future<void> _count92(bool second) async {
    final actor = _signedMember86;
    if (actor == null || state.safety67['compare92'] != true) return;
    try {
      await _requestJson({
        'op': 'safety67',
        'choice': 'compare92',
        'viewer': actor,
        'second': second,
      });
    } catch (_) {
      // Analytics never hold up a conversation, and are never queued.
    }
  }

  void _release92(Object screen) {
    if (_archives92.remove(screen) == null) return;
    scheduleMicrotask(() {
      if (ref.mounted && state.me != null) unawaited(refresh());
    });
  }

  List<Json> _windows92() {
    final seen = <String>{};
    return _archives92.values
        .toList()
        .reversed
        .where((r) => seen.add(r['key'] as String))
        .take(4)
        .toList();
  }

  final _uri = Uri.base.resolve('/api/community');
  Map<String, String> _focus = const {};
  Map<String, String> get focus => _focus;
  void endFocus() {
    if (_focus.isNotEmpty) {
      _focus = const {};
      clearSharedRoute();
    }
  }

  /// Set after publishing words that may describe a crisis. Only the author
  /// sees the offer, and dismissing it leaves nothing behind.
  final careOffer = ValueNotifier(false);

  static const _answerPage = 20, _answerLimit = 500;
  String? _answersOf;
  int _answers = _answerPage;
  bool canShowAnswers(String scenario) =>
      _answersOf != scenario || _answers < _answerLimit;
  Future<void> showAnswers(String scenario) async {
    if (_answersOf != scenario) _answers = _answerPage;
    _answersOf = scenario;
    _answers = math.min(_answerLimit, _answers + 40);
    await refresh();
  }

  void endAnswers() => _answersOf = null;

  _SessionKeys? _keys;
  void _session(String? token, [_SessionKeys? keys]) {
    final client = ref.read(liveHttpProvider);
    _pulse.stop(signOut: true);
    _visit74.reset();
    _tide = null;
    _archives92.clear();
    _keys = keys;
    final game = ref.read(_playground);
    if (game != null && game.client == client) game.unlocked = keys;
    if (client is _AccountClient) {
      if (client._token case final old? when old != token) {
        _releasePush73();
        unawaited(forgetDevice(old));
      }
      client.remember(token);
      setTabVault(keys?.encode());
    }
  }

  Future<Json> crypt(Json action) async {
    final crypto = ref.read(liveVaultProvider);
    final game = ref.read(_playground);
    final secret = _keys?.local ?? game?.world.exampleSessions[state.me?.id];
    if (secret == null && (game != null || identical(crypto, webVault))) {
      throw const CommunityError('gh_vault');
    }
    return _vault(crypto, {...action, 'local': secret});
  }

  Future<void> authenticate(
    String op,
    String username,
    String password, {
    bool keepLegacy = false,
    String invite75 = '',
    String? recoveryCode,
    bool stay = false,
    int? joinAs,
  }) async {
    if (state.busy ||
        state.signedIn ||
        state.recoveryCode != null ||
        !const {'register', 'login', 'recover'}.contains(op)) {
      throw const CommunityError('gh_busy');
    }
    _timer?.cancel();
    ++_request;
    state = state.status(busy: true);
    final crypto = ref.read(liveVaultProvider);
    final input = {'username': username, 'password': password};
    try {
      if (op == 'recover') {
        final proof = await _vault(crypto, {
          'op': 'recoverProof',
          'username': username,
          'code': recoveryCode,
        });
        if (!ref.mounted) return;
        final request = {'username': username, 'proof': proof['proof']};
        final backup = await _requestJson({
          'op': 'recoverStart',
          ...request,
        }, true);
        final reset = await _vault(crypto, {
          'op': 'recover',
          ...input,
          'code': recoveryCode,
          'vault': backup['vault'],
        });
        if (!ref.mounted) return;
        final result = await _requestJson({
          'op': 'recoverFinish',
          ...request,
          'password': reset['password'],
          'vault': reset['vault'],
        }, true);
        if (!ref.mounted) return;
        if (result['ok'] != true) throw const CommunityError('gh_network');
        _session(null);
        state = LiveState(loaded: true, recoveryCode: reset['code'] as String);
        return;
      }
      final register = op == 'register';
      final prepared = await _vault(crypto, {
        'op': register ? 'create' : 'credential',
        ...input,
      });
      if (!ref.mounted) return;
      final response = await _requestJson({
        'op': op,
        'username': username,
        'password': prepared['password'],
        if (register) 'vault': prepared['vault'],
        if (register && invite75.isNotEmpty) 'invite75': invite75,
        if (register && keepLegacy && state.previousName != null)
          'keepLegacy': true,
        if (stay) 'remember': true,
      }, true);
      final token = response['token'];
      if (!ref.mounted) return;
      if (response['ok'] != true ||
          token is! String ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(token) ||
          response['vault'] is! Json) {
        throw const CommunityError('gh_network');
      }
      final envelope = response['vault'] as Json;
      final unlocked = register
          ? prepared
          : await _vault(crypto, {'op': 'unlock', ...input, 'vault': envelope});
      if (!ref.mounted) return;
      if (register &&
          (envelope['pub'] != (prepared['vault'] as Json)['pub'] ||
              envelope['wrapped'] != (prepared['vault'] as Json)['wrapped'])) {
        throw const CommunityError('gh_vault');
      }
      final keys = _SessionKeys(unlocked['local'] as String, envelope);
      _session(token, keys);
      if (stay && ref.read(liveHttpProvider) is _AccountClient) {
        await keepDevice(token, keys.encode());
        if (!ref.mounted) return;
      }
      if (register) {
        _joinAs = joinAs;
        state = LiveState(
          loaded: true,
          signedIn: true,
          recoveryCode: prepared['code'] as String,
        );
        return;
      }
    } catch (_) {
      if (ref.mounted) state = state.status();
      rethrow;
    }
    if (!ref.mounted) return;
    state = state.status();
    await refresh();
  }

  Future<void> confirmRecovery() async {
    if (state.recoveryCode == null) return;
    final avatar = _joinAs;
    _joinAs = null;
    _joining = avatar != null;
    state = const LiveState();
    await refresh();
    if (!ref.mounted || avatar == null) return;
    try {
      // An account that kept its earlier persona already belongs to someone.
      if (state.signedIn && state.me == null && !state.busy) {
        await send('join', {'avatar': avatar, 'adult': true});
      }
    } catch (_) {
      /* The page for choosing a drawing asks again. */
    }
    if (!ref.mounted) return;
    _joining = false;
    if (state.me == null) state = state.status();
  }

  Future<String> rotateCode(String username, String password) async {
    final keys = _keys;
    if (!state.signedIn || keys == null || state.busy) {
      throw const CommunityError('gh_login');
    }
    final rotated = await _vault(ref.read(liveVaultProvider), {
      'op': 'rotate',
      'username': username,
      'password': password,
      'vault': keys.envelope,
    });
    if (!ref.mounted || _keys != keys) throw const CommunityError('gh_session');
    final answer = await _requestJson({
      'op': 'rotate',
      'username': username,
      'password': rotated['password'],
      'vault': rotated['vault'],
    }, true);
    if (answer['ok'] != true || !ref.mounted || _keys != keys) {
      throw const CommunityError('gh_session');
    }
    return rotated['code'] as String;
  }

  Future<void> logout() async {
    if (state.busy || !state.signedIn) return;
    _timer?.cancel();
    ++_request;
    final result = _requestJson({'op': 'logout'}, true);
    endFocus();
    _session(null);
    state = const LiveState(loaded: true, busy: true);
    try {
      await result;
    } catch (_) {
      /* Always close the local session, including offline. */
    }
    if (ref.mounted) state = const LiveState(loaded: true);
  }

  @override
  LiveState build() {
    _pulse = _Pulse72();
    ref.onDispose(_pulse.dispose);
    ref.onDispose(_visit74.reset);
    ref.onDispose(() => _timer?.cancel());
    final game = ref.read(_playground);
    if (game != null) {
      _keys = game.world.account == null ? null : game.unlocked;
      final events = game.widget.events69;
      if (events != null) {
        void sync() {
          if (ref.mounted && !state.busy) unawaited(refresh());
        }

        events.addListener(sync);
        ref.onDispose(() => events.removeListener(sync));
      }
    } else {
      _keys = _SessionKeys.restore();
      if (_keys == null && readTabSession() != null) setTabSession(null);
    }
    _focus = liveFocus(ref.read(liveLocationProvider));
    if (game == null) _watchFaults86(this);
    scheduleMicrotask(() => refresh());
    return const LiveState();
  }

  void active(bool visible) {
    if (visible && !_visible) _visit74.resume();
    _visible = visible;
    _timer?.cancel();
    if (!visible && !_pulse.alerts.value) _pulse.stop();
    if (visible) unawaited(_look());
  }

  void _schedule() {
    _timer?.cancel();
    if (!ref.mounted ||
        (!_visible && !_pulse.alerts.value) ||
        state.me == null ||
        ref.read(_playground) != null) {
      if (ref.mounted) _pulse.stop(signOut: state.me == null);
      return;
    }
    final transport = ref.read(liveHttpProvider);
    if (state.extended72 &&
        transport is _AccountClient &&
        transport._token != null) {
      _pulse.sync(this, state.me!.id, transport._token!);
    } else {
      _pulse.stop();
    }
    // A working live stream reports changes itself. The timer is the fallback.
    _timer = Timer(
      Duration(
        seconds: state.offline
            ? 24
            : _pulse.live
            ? 30
            : 12,
      ),
      _look,
    );
  }

  Future<Json> _requestJson([Json? payload, bool auth = false]) async {
    final client = ref.read(liveHttpProvider);
    final query = {
      ..._focus,
      if (_archives92.isNotEmpty) 'history92': jsonEncode(_windows92()),
      if (_answersOf case final id?) ...{'round': id, 'take': '$_answers'},
    };
    final result =
        await (payload == null
                ? client.get(
                    query.isEmpty ? _uri : _uri.replace(queryParameters: query),
                    headers: {
                      'Accept': 'application/json',
                      if (_tide case final tide?) 'X-Ghareeb-Tide': tide,
                    },
                  )
                : client.post(
                    auth ? _uri.resolve('/api/account') : _uri,
                    headers: {
                      'Content-Type': 'application/json',
                      'X-Ghareeb': '1',
                    },
                    body: utf8.encode(jsonEncode(payload)),
                  ))
            .timeout(const Duration(seconds: 14));
    if (result.statusCode == 401) throw const CommunityError('gh_login');
    final data = jsonDecode(utf8.decode(result.bodyBytes)) as Json;
    if (result.statusCode != 200 || data.containsKey('error')) {
      throw CommunityError(data['error'] as String? ?? 'gh_network');
    }
    return data;
  }

  /// One request about open groups. They have their own address, so nothing
  /// said in a group ever makes this page read the whole community.
  Future<Json> groups(Json fields) => _beside('/api/groups', fields);

  /// One request about the day's stranger, for the same reason.
  Future<Json> strangers(Json fields) => _beside('/api/meet', fields);

  Future<Json> _beside(String path, Json fields) async {
    final viewer = state.me?.id;
    if (viewer == null || ref.read(_playground) != null) {
      throw const CommunityError('gh_session');
    }
    final result = await ref
        .read(liveHttpProvider)
        .post(
          _uri.resolve(path),
          headers: {'Content-Type': 'application/json', 'X-Ghareeb': '1'},
          body: utf8.encode(jsonEncode({...fields, 'viewer': viewer})),
        )
        .timeout(const Duration(seconds: 14));
    final data = jsonDecode(utf8.decode(result.bodyBytes)) as Json;
    if (result.statusCode != 200 || data['ok'] != true) {
      throw CommunityError(data['error'] as String? ?? 'gh_network');
    }
    if (!ref.mounted || state.me?.id != viewer) {
      throw const CommunityError('gh_session');
    }
    return data;
  }

  // Do not block the opened thread, mark sibling alerts, or carry a
  // delayed acknowledgement into the next account.
  Future<void> readAlert94(Json event) async {
    final actor = state.me?.id;
    if (actor == null ||
        state.safety67['shelf94'] != true ||
        !state.unread(event) ||
        !state.activity.any(
          (a) => LiveState.receipt94(a) == LiveState.receipt94(event),
        )) {
      return;
    }
    try {
      await _requestJson({
        'op': 'safety67',
        'viewer': actor,
        'choice': 'read94',
        'receipt': LiveState.receipt94(event),
      });
      if (ref.mounted && state.me?.id == actor) await refresh();
    } on Object {
      // A failed receipt leaves the original unread indicator intact.
    }
  }

  /// Brings one persona into view, as a link to it does.
  Future<void> meet(String member) async {
    _focus = {'person': member};
    await refresh();
  }

  /// Always reads the community again: after saving, and when a person asks.
  Future<void> refresh() {
    _tide = null;
    return _look();
  }

  /// Reads the community only if something changed since the last reading.
  Future<void> _look() async {
    if (!ref.mounted || state.busy || state.recoveryCode != null) return;
    final rev = ++_request;
    try {
      final data = await _requestJson();
      if (!ref.mounted || rev != _request) return;
      if (data['same'] == true) {
        final rooms = data['rooms'] as Json? ?? const {};
        final meets = data['meets'] as Json? ?? const {};
        if (state.offline ||
            state.error != null ||
            !mapEquals(rooms, state.rooms87) ||
            !mapEquals(meets, state.meets88)) {
          state = state.status(rooms: rooms, meets: meets);
        }
        _visit74.observe(this, state);
        return;
      }
      if (data['signedIn'] != true) _session(null);
      _tide = data['tide'] as String?;
      final next = LiveState.fromJson(data);
      _pulse.received(state, next);
      state = next;
      if (ref.mounted && rev == _request && ref.read(_playground) == null) {
        _visit74.observe(this, next);
      }
    } catch (e) {
      if (!ref.mounted || rev != _request) return;
      final code = e is CommunityError ? e.code : 'gh_network';
      if (code == 'gh_login' || code == 'gh_session') {
        _session(null);
        state = const LiveState(loaded: true);
      } else if (code == 'gh_suspended' || code == 'gh_forbidden') {
        _tide = null;
        state = LiveState(loaded: true, offline: true, error: code);
      } else {
        state = state.status(error: code);
      }
    } finally {
      if (ref.mounted && rev == _request) _schedule();
    }
  }

  Future<void> send(String op, Json params) async {
    if (state.busy) throw const CommunityError('gh_busy');
    if (op == 'ties67' &&
        params['action'] == 'send' &&
        ref.read(_playground) == null &&
        (params.containsKey('body') ||
            params['boxes'] is! List ||
            (params['boxes'] as List).isEmpty)) {
      throw const CommunityError('gh_vault');
    }
    final owner = state.me?.id;
    if (!state.signedIn || (owner == null) != (op == 'join')) {
      throw const CommunityError('gh_session');
    }
    _timer?.cancel();
    ++_request;
    state = state.status(busy: true);
    try {
      final reply = await _requestJson({
        ...params,
        'op': op,
        if (owner != null) 'viewer': owner,
      });
      if (reply['ok'] != true) throw const CommunityError('gh_network');
      if (reply['care'] == true) careOffer.value = true;
    } catch (e) {
      if (!ref.mounted) return;
      state = state.status();
      if (e is CommunityError &&
          [
            'gh_login',
            'gh_session',
            'gh_suspended',
            'gh_forbidden',
            'gh_missing',
            'gh_same_move',
            'gh_key',
            'gh_taken',
          ].contains(e.code)) {
        if (['gh_login', 'gh_session', 'gh_suspended'].contains(e.code)) {
          state = const LiveState();
        }
        await refresh();
      } else {
        _schedule();
      }
      rethrow;
    }
    if (!ref.mounted) return;
    state = state.status();
    // A lost follow-up read must not make the editor resubmit a saved entry.
    await refresh();
  }
}

String _liveError(String? code) => switch (code) {
  'gh_limited_reply' => tr('صاحب الكلام فاتح الردود للي بيتابعهم بس.'),
  'gh_session' || 'gh_login' => tr('انتهت الجلسة. سجّل الدخول من جديد.'),
  'gh_key' => tr('أعضاء المجموعة اتغيّروا. راجعهم قبل ما تبعت تاني.'),
  'gh_same_move' => tr(
    'دي نفس خطوتك الأخيرة. لو حابب تضيف تفصيلة، ردّ على اختيارك.',
  ),
  'gh_paused' => tr('النشر والتواصل متوقّفين مؤقتًا. راجع مركز الأمان.'),
  'gh_closed' => tr('النشر العام متوقف مؤقتًا من إدارة غريب. كلامك لسه مكانه.'),
  'gh_look' => tr('شكلك اتغيّر من قريب. هيرجع يتغيّر بعد ما الأسبوع يخلص.'),
  'gh_slow' => tr('استنّى شوية قبل ما تبعت تاني.'),
  'gh_limit' => tr('وصلت لحدّ المشاركة مؤقتًا. جرّب بعد شوية.'),
  'gh_meet_none' => tr('مفيش غريب متاح دلوقتي. جرّب بعد شوية.'),
  'gh_meet_wait' => tr('قابلت غريب النهارده. الجاي بكرة.'),
  'gh_meet_answered' => tr('ردّ على رسالتك خلاص. كمّلوا في الرسائل.'),
  'gh_meet_few' => tr('محتاج ٣ مواقف على الأقل.'),
  'gh_meet_full' => tr('الكارت بيشيل ٢٤ موقف. شيل واحد الأول.'),
  'gh_room_out' => tr('اللي بيديروا المجموعة دي قفلوا دخولك ليها.'),
  'gh_room_full' => tr('المجموعة كملت. جرّب مجموعة تانية.'),
  'gh_room_limit' => tr('تقدر تدير ٣ مجموعات وتدخل لحد ٣٠. سيب واحدة الأول.'),
  'gh_room_stopped' => tr('المجموعة دي متوقفة من إدارة غريب.'),
  _ => errorText(CommunityError(code ?? 'gh_network')),
};

Future<bool> _act(
  BuildContext context,
  WidgetRef ref,
  String op,
  Json params, {
  String? success,
  // An open editor shows the reason next to its button instead.
  ValueChanged<String>? failed,
}) async {
  if (!context.mounted) return false;
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await ref.read(liveProvider.notifier).send(op, params);
    if (context.mounted && success != null) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(success),
            duration: const Duration(seconds: 2),
            showCloseIcon: true,
          ),
        );
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      final reason = _liveError(e is CommunityError ? e.code : null);
      if (failed != null) {
        failed(reason);
      } else if (ModalRoute.of(context) is PopupRoute) {
        // The page's own bar would sit dimmed behind the open sheet, where
        // a screen reader can't reach it either.
        _notice81(context, reason);
      } else {
        messenger?.showSnackBar(SnackBar(content: Text(reason)));
      }
    }
    return false;
  }
}

String _newId() {
  final random = math.Random.secure();
  final b = List.generate(16, (_) => random.nextInt(256));
  b[6] = (b[6] & 15) | 64;
  b[8] = (b[8] & 63) | 128;
  final hex = b.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
  return [
    hex.substring(0, 8),
    hex.substring(8, 12),
    hex.substring(12, 16),
    hex.substring(16, 20),
    hex.substring(20),
  ].join('-');
}

String _age(BuildContext context, DateTime date) {
  final m = MaterialLocalizations.of(context);
  final now = DateTime.now();
  final local = date.toLocal();
  return DateUtils.isSameDay(now, local)
      ? m.formatTimeOfDay(TimeOfDay.fromDateTime(local))
      : m.formatShortDate(local);
}
