part of 'network.dart';

/// Only this tab's short-lived server-issued session is retained. Passwords
/// and user names are never copied into the old demo preference store.
class _AccountClient extends http.BaseClient {
  final _base = http.Client();
  String? _token = readTabSession();

  void remember(String? value) {
    _token = value;
    setTabSession(value);
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final allowed =
        request.url.origin == Uri.base.origin &&
        const {
          '/api/community',
          '/api/direct',
          '/api/events',
          '/api/push',
          '/api/groups',
          '/api/meet',
          '/api/account',
        }.contains(request.url.path);
    if (!allowed) throw const CommunityError('gh_forbidden');
    request.followRedirects = false;
    if (_token case final value?) {
      request.headers['X-Ghareeb-Session'] = value;
    }
    return _base.send(request);
  }

  @override
  void close() => _base.close();
}

final liveLocationProvider = Provider<Uri>((ref) => Uri.base);
final _uuid = RegExp(
  r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$',
  caseSensitive: false,
);

/// Choose just one public resource. Neither the return path nor session
/// headers may be supplied through a shared URL.
Map<String, String> liveFocus(Uri location) {
  final params = location.queryParametersAll;
  if (params.containsKey('scenario') ||
      location.fragment.startsWith('guess=') ||
      (params.containsKey('person') && params.containsKey('post'))) {
    return const {};
  }
  for (final k in ['person', 'post']) {
    final ids = params[k];
    if (ids != null && ids.length == 1 && _uuid.hasMatch(ids.single)) {
      return {k: ids.single.toLowerCase()};
    }
  }
  return const {};
}

Future<void> _shareResource(
  BuildContext context,
  String kind,
  String id,
) async {
  final game = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(_playground);
  if (game != null) return _copyLocal(context, game, kind, id);
  final link = Uri.https(siteHost, '/', {kind: id});
  try {
    await Clipboard.setData(ClipboardData(text: link.toString()));
    if (context.mounted) {
      notice(
        context,
        kind == 'person'
            ? context.tr('اتنسخ رابط شخصيتك.')
            : kind == 'group'
            ? context.tr('اتنسخ لينك المجموعة. ابعته للي تحب يدخلها.')
            : context.tr('اتنسخ رابط المشاركة.'),
      );
    }
  } catch (_) {
    if (!context.mounted) return;
    await showPageDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('تعذّر النسخ.')),
        content: SelectableText(
          link.toString(),
          textDirection: TextDirection.ltr,
        ),
        actions: [
          TextButton(
            onPressed: () => closePage(ctx),
            child: Text(ctx.tr('إغلاق')),
          ),
        ],
      ),
    );
  }
}

Future<void> _shareMember(BuildContext context, String id) =>
    _shareResource(context, 'person', id);
Future<void> _sharePost(BuildContext context, String id) =>
    _shareResource(context, 'post', id);
