part of 'network.dart';

bool _community72(WidgetRef ref) =>
    ref.watch(_playground) != null || ref.watch(liveProvider).extended72;
bool _readCommunity72(WidgetRef ref) =>
    ref.read(_playground) != null || ref.read(liveProvider).extended72;

VoidCallback _watchPulse72(WidgetRef ref, VoidCallback onChange) {
  final signal = ref.read(liveProvider.notifier)._pulse.direct;
  signal.addListener(onChange);
  return () => signal.removeListener(onChange);
}

/// Reconnect after a bounded stream. Fetching after the first frame also
/// covers writes between the last GET and a (re)subscription. A separate
/// client keeps cancellation from interrupting pending writes.
class _Pulse72 {
  final direct = ValueNotifier(0);
  final alerts = ValueNotifier(false);

  /// Moves when the open group does.
  final room = ValueNotifier(0);
  String? _room, _token;
  String? _owner;
  Timer? _retry, _merge;
  _AccountClient? _stream;
  bool _disposed = false;
  int _failures = 0;

  /// The stream answered and has not failed since.
  bool live = false;
  void stop({bool signOut = false}) {
    _retry?.cancel();
    _retry = null;
    _merge?.cancel();
    _stream?.close();
    _stream = null;
    _owner = _token = null;
    live = false;
    if (signOut && !_disposed) alerts.value = false;
  }

  void dispose() {
    _disposed = true;
    stop();
    direct.dispose();
    room.dispose();
    alerts.dispose();
  }

  /// Listens to one group while its page is open. The stream is opened again
  /// with its number, and the server checks the membership on every look.
  void follow(LiveController controller, String? id) {
    if (_disposed || _room == id) return;
    _room = id;
    final owner = _owner, token = _token;
    if (owner == null || token == null) return;
    _retry?.cancel();
    _retry = null;
    final old = _stream;
    _stream = null;
    old?.close();
    unawaited(_open(controller, owner, token));
  }

  void sync(LiveController controller, String owner, String token) {
    if (_disposed || _owner == owner && (_stream != null || _retry != null)) {
      return;
    }
    stop(signOut: _owner != null && _owner != owner);
    _owner = owner;
    _token = token;
    unawaited(_open(controller, owner, token));
  }

  Future<void> _open(
    LiveController controller,
    String owner,
    String token,
  ) async {
    final client = _AccountClient().._token = token;
    _stream = client;
    bool valid() => !_disposed && _owner == owner && identical(client, _stream);
    void update(bool chat) {
      if (!valid()) return;
      if (chat) direct.value++;
      if (_merge?.isActive ?? false) return;
      _merge = Timer(const Duration(milliseconds: 100), () {
        if (!_disposed && _owner == owner) unawaited(controller._look());
      });
    }

    var started = false;
    try {
      final req = http.Request('GET', Uri.base.resolve('/api/events'))
        ..headers.addAll({
          'Accept': 'text/event-stream',
          'X-Ghareeb-Viewer': owner,
          if (_room case final id?) 'X-Ghareeb-Room': id,
        });
      final res = await client.send(req).timeout(const Duration(seconds: 12));
      if (!valid()) return;
      if (res.statusCode == 401 || res.statusCode == 403) {
        unawaited(controller._look());
        return;
      }
      if (res.statusCode != 200 ||
          !(res.headers['content-type'] ?? '').startsWith(
            'text/event-stream',
          )) {
        return;
      }
      await for (final line
          in res.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .timeout(const Duration(seconds: 16))) {
        if (!valid()) return;
        if (line == 'data: revoked') {
          unawaited(controller._look());
          return;
        }
        if (line == 'data: ready') {
          _failures = 0;
          started = live = true;
          update(true);
          if (_room != null) room.value++;
        } else if (line == 'data: feed' || line == 'data: direct') {
          update(line == 'data: direct');
        } else if (line == 'data: room') {
          room.value++;
        }
      }
    } catch (_) {
      // Normal GET timers keep working on networks that buffer SSE.
    } finally {
      client.close();
      if (valid()) {
        _stream = null;
        if (!started) {
          _failures = math.min(5, _failures + 1);
          live = false;
        }
        _retry = Timer(
          Duration(milliseconds: started ? 500 : 700 * (1 << _failures)),
          () {
            _retry = null;
            if (!_disposed && _owner == owner) sync(controller, owner, token);
          },
        );
      }
    }
  }

  void received(LiveState old, LiveState next) {
    if (_disposed ||
        !alerts.value ||
        _owner == null ||
        old.me?.id != _owner ||
        next.me?.id != _owner) {
      return;
    }
    final known = {
      for (final e in old.activity) (e['kind'], e['id'], e['created_at']),
    };
    final changed = next.activity.any(
      (e) =>
          next.unread(e) &&
          !known.contains((e['kind'], e['id'], e['created_at'])),
    );
    if ((next.hasUnreadDirect && !old.hasUnreadDirect) || changed) {
      if (!liveAlert73(tr('غريب · عندك نشاط جديد'))) alerts.value = false;
    }
  }
}
