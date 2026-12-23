part of 'network.dart';

// The server also deletes the subscription when the session is revoked.
// Local cancellation starts immediately, including when logout is offline.
void _releasePush73() {
  unawaited(browserPush73({'op': 'release'}).then<void>((_) {}));
}

enum _PushMode73 {
  checking,
  available,
  subscribed,
  foreground,
  install,
  denied,
  unsupported,
  retry,
}

class _BrowserNotifications72 extends ConsumerStatefulWidget {
  const _BrowserNotifications72();

  @override
  ConsumerState<_BrowserNotifications72> createState() =>
      _BrowserNotificationsState73();
}

class _BrowserNotificationsState73
    extends ConsumerState<_BrowserNotifications72>
    with WidgetsBindingObserver {
  late final String? _owner;
  late final _Pulse72 _pulse;
  late final _AccountClient? _client;
  late final String? _token;
  _PushMode73 mode = _PushMode73.checking;
  String? key, endpoint, lease;
  bool messages = true, activity = true, busy = false, testAccepted = false;
  bool denied = false;

  @override
  void initState() {
    super.initState();
    _owner = ref.read(liveProvider).me?.id;
    _pulse = ref.read(liveProvider.notifier)._pulse;
    final client = ref.read(liveHttpProvider);
    _client = client is _AccountClient ? client : null;
    _token = _client?._token;
    WidgetsBinding.instance.addObserver(this);
    if (_valid) {
      unawaited(_check());
    } else {
      mode = _PushMode73.unsupported;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _valid && !busy) {
      unawaited(_check());
    }
  }

  bool get _valid =>
      mounted &&
      !_pulse._disposed &&
      _owner != null &&
      _token != null &&
      _client?._token == _token &&
      ref.read(_playground) == null &&
      ref.read(liveProvider).extended72 &&
      ref.read(liveProvider).me?.id == _owner;

  Future<Json> _request([String? op, Json fields = const {}]) async {
    if (!_valid) throw const CommunityError('gh_session');
    final uri = Uri.base.resolve('/api/push');
    final headers = {'X-Ghareeb-Viewer': _owner!, 'Accept': 'application/json'};
    final response =
        await (op == null
                ? _client!.get(uri, headers: headers)
                : _client!.post(
                    uri,
                    headers: {
                      ...headers,
                      'X-Ghareeb': '1',
                      'Content-Type': 'application/json',
                    },
                    body: utf8.encode(
                      jsonEncode({'op': op, 'viewer': _owner, ...fields}),
                    ),
                  ))
            .timeout(const Duration(seconds: 14));
    if (!_valid) throw const CommunityError('gh_session');
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
    if (response.statusCode != 200 || data['ok'] != true) {
      throw CommunityError(data['error'] as String? ?? 'gh_network');
    }
    return data;
  }

  Future<void> _check() async {
    if (!_valid || busy) return;
    setState(() => busy = true);
    try {
      final browser = await browserPush73({'op': 'probe'});
      if (!_valid) return;
      final capability = browser['mode'];
      denied = capability == 'denied';
      endpoint = browser['endpoint'] as String?;
      lease = browser['lease'] as String?;
      if (endpoint != null) {
        final info = await _request('status', {'endpoint': endpoint});
        if (info['subscribed'] == true) {
          final adopted = await browserPush73({
            'op': 'adopt',
            'endpoint': endpoint,
            'lease': lease,
          });
          if (!_valid) return;
          if (adopted['mode'] != 'subscribed') {
            throw const CommunityError('gh_network');
          }
          messages = info['messages'] != false;
          activity = info['activity'] != false;
          mode = _PushMode73.subscribed;
          _pulse.alerts.value = false;
          return;
        }
        endpoint = null;
      }
      if (capability != 'push') {
        mode = switch (capability) {
          'install' => _PushMode73.install,
          'foreground' => _PushMode73.foreground,
          'denied' => _PushMode73.denied,
          'error' => _PushMode73.retry,
          _ => _PushMode73.unsupported,
        };
        if (mode != _PushMode73.foreground) _pulse.alerts.value = false;
        return;
      }
      final config = await _request();
      key = config['key'] as String?;
      if (config['enabled'] != true || key == null) {
        mode = _PushMode73.foreground;
        return;
      }
      final worker = await browserPush73({
        'op': 'prepare',
        'key': key,
      }).timeout(const Duration(seconds: 12));
      if (!_valid) return;
      mode = worker['mode'] == 'ready'
          ? _PushMode73.available
          : _PushMode73.foreground;
      if (mode == _PushMode73.available) _pulse.alerts.value = false;
    } catch (error) {
      mode = error is CommunityError && error.code == 'gh_invalid'
          ? _PushMode73.foreground
          : _PushMode73.retry;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _toggle(bool value) async {
    if (!_valid || busy) return;
    setState(() {
      busy = true;
      testAccepted = false;
    });
    var retry = false;
    try {
      if (mode == _PushMode73.foreground) {
        final allowed = value && await enableLocalAlerts69();
        if (!mounted || !_valid) return;
        _pulse.alerts.value =
            allowed && liveAlert73(tr('تنبيهات المتصفح للجلسة دي'));
        if (value && !_pulse.alerts.value) {
          notice(
            context,
            context.tr('تنبيهات الجهاز مش متاحة. تقدر تتابع النشاط جوّه غريب.'),
          );
          retry = true;
        } else if (_pulse.alerts.value) {
          unawaited(ref.read(liveProvider.notifier).refresh());
        }
      } else if (value && mode == _PushMode73.available) {
        // Request permission before the first async yield of the tap.
        final sub = await browserPush73({
          'op': 'enable',
          'key': key,
          'lease': lease,
        });
        if (sub['mode'] == 'dismissed') return;
        if (sub['mode'] == 'denied') {
          mode = _PushMode73.denied;
          denied = true;
          return;
        }
        if (sub['mode'] == 'error' || sub['mode'] == 'foreground') {
          mode = _PushMode73.foreground;
          return;
        }
        if (sub['mode'] != 'subscribed' || sub['endpoint'] is! String) {
          throw const CommunityError('gh_network');
        }
        final binding = {'endpoint': sub['endpoint'], 'lease': sub['lease']};
        final Json result;
        try {
          result = await _request('subscribe', {'endpoint': sub['endpoint']});
          if (result['subscribed'] != true) {
            throw const CommunityError('gh_network');
          }
        } catch (_) {
          await browserPush73({'op': 'abort', ...binding});
          rethrow;
        }
        final commit = await browserPush73({'op': 'commit', ...binding});
        if (!_valid) return;
        if (commit['mode'] != 'subscribed') {
          throw const CommunityError('gh_network');
        }
        _pulse.alerts.value = false;
        endpoint = sub['endpoint'] as String;
        messages = result['messages'] != false;
        activity = result['activity'] != false;
        mode = _PushMode73.subscribed;
      } else if (!value && mode == _PushMode73.subscribed) {
        await _request('unsubscribe', {'endpoint': endpoint});
        if (!_valid) return;
        await browserPush73({'op': 'disable', 'endpoint': endpoint});
        retry = true;
      }
    } catch (error) {
      if (error is CommunityError && error.code == 'gh_invalid') {
        mode = _PushMode73.foreground;
      } else if (mounted && _valid) {
        notice(
          context,
          context.tr('الاتصال ما اكتملش. اتأكد من الإنترنت وجرّب تاني.'),
        );
        retry = true;
      }
    } finally {
      if (mounted) setState(() => busy = false);
      if (_valid && retry) await _check();
    }
  }

  Future<void> _change({bool? direct, bool? social}) async {
    if (!_valid || busy || mode != _PushMode73.subscribed) return;
    setState(() {
      busy = true;
      testAccepted = false;
    });
    var retry = false;
    try {
      if (direct == null || social == null) {
        final result = await _request('test', {'endpoint': endpoint});
        if (result['accepted'] != true) {
          throw const CommunityError('gh_network');
        }
        testAccepted = true;
      } else {
        await _request('preferences', {
          'endpoint': endpoint,
          'messages': direct,
          'activity': social,
        });
        messages = direct;
        activity = social;
      }
    } catch (error) {
      if (mounted && _valid) {
        final code = error is CommunityError ? error.code : 'gh_network';
        notice(
          context,
          code == 'gh_slow'
              ? _liveError(code)
              : context.tr('الاتصال ما اكتملش. اتأكد من الإنترنت وجرّب تاني.'),
        );
        retry = code != 'gh_slow';
      }
    } finally {
      if (mounted) setState(() => busy = false);
      if (_valid && retry) await _check();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_owner != ref.watch(liveProvider).me?.id) {
      return const SizedBox.shrink();
    }
    final subscribed = mode == _PushMode73.subscribed;
    final fallback = mode == _PushMode73.foreground;
    final canToggle = subscribed || fallback || mode == _PushMode73.available;
    final blocked = context.tr(
      'الإشعارات مقفولة. اسمح بيها من إعدادات المتصفح أو الجهاز، وجرّب تاني.',
    );
    final title = fallback
        ? context.tr('تنبيهات المتصفح للجلسة دي')
        : context.tr('تنبيهات الجهاز');
    final detail = switch (mode) {
      _PushMode73.install => context.tr(
        'على آيفون أو آيباد، افتح غريب في سفاري واختار مشاركة ثم إضافة إلى الشاشة الرئيسية. افتحه من الأيقونة وفعّل التنبيهات هنا.',
      ),
      _PushMode73.denied => blocked,
      _PushMode73.foreground => context.tr(
        'طالما غريب مفتوح، التنبيه هيظهر من غير أسماء أو نصوص.',
      ),
      _PushMode73.unsupported => context.tr(
        'تنبيهات الجهاز مش متاحة. تقدر تتابع النشاط جوّه غريب.',
      ),
      _PushMode73.retry => context.tr(
        'الاتصال ما اكتملش. اتأكد من الإنترنت وجرّب تاني.',
      ),
      _PushMode73.checking => '',
      _ =>
        denied
            ? blocked
            : context.tr(
                'تنبيه من غير أسماء أو نصوص، حتى لو غريب مقفول. لحساب واحد في المتصفح ده.',
              ),
    };
    return Padding(
      key: const ValueKey('notifications73'),
      padding: const EdgeInsets.only(bottom: 14),
      child: Paper(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (canToggle)
              ValueListenableBuilder<bool>(
                valueListenable: _pulse.alerts,
                builder: (context, foreground, _) => SwitchListTile.adaptive(
                  key: const ValueKey('toggle-push73'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(title),
                  value: subscribed || (fallback && foreground),
                  onChanged: busy ? null : _toggle,
                ),
              )
            else
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (detail.isNotEmpty) Text(detail),
            if (subscribed || mode == _PushMode73.available) ...[
              const SizedBox(height: 6),
              Text(
                context.tr(
                  'بتقف لما تسجّل خروج أو تنتهي الجلسة خلال ٧ أيام من الدخول. فعّلها تاني بعد ما تدخل.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (subscribed && !denied) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final (id, label, dm, feed) in [
                    ('all', context.tr('الكل'), true, true),
                    ('messages', context.tr('الرسائل'), true, false),
                    ('activity', context.tr('النشاط'), false, true),
                  ])
                    ChoiceChip(
                      key: ValueKey('push73-$id'),
                      label: Text(label),
                      selected: messages == dm && activity == feed,
                      onSelected: busy
                          ? null
                          : (_) => _change(direct: dm, social: feed),
                    ),
                ],
              ),
              OutlinedButton(
                key: const ValueKey('test-push73'),
                onPressed: busy ? null : () => _change(),
                child: Text(context.tr('ابعت تنبيه تجريبي')),
              ),
              if (testAccepted)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    context.tr(
                      'خدمة الإشعارات قبلت الطلب. اتأكد إن التنبيه ظهر على جهازك.',
                    ),
                  ),
                ),
            ],
            if (busy)
              const LinearProgressIndicator(minHeight: 2)
            else if (mode == _PushMode73.retry || mode == _PushMode73.denied)
              TextButton(
                onPressed: _check,
                child: Text(context.tr('إعادة المحاولة')),
              ),
          ],
        ),
      ),
    );
  }
}
