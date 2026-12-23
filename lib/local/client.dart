import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../data/repository.dart';
import 'world.dart';

/// Implements the live transport contract in-process. Never creates a network
/// client, forwards an unknown route, or consults the hosted member session.
class PlaygroundClient extends http.BaseClient {
  PlaygroundClient(this.world, {required this.persist, required this.vault});
  final LocalWorld world;
  final void Function() persist;
  final Future<Json> Function(Json) vault;
  bool _closed = false;
  final _preparing = <String, Future<void>>{};
  @override
  void close() {
    _closed = true;
  }

  void _check(String viewer) {
    if (_closed || world.viewer != viewer) {
      throw const CommunityError('gh_session');
    }
  }

  Future<void> _ready(String id, String viewer) async {
    if (!world.examples.contains(id) || world.exampleSessions.containsKey(id)) {
      return;
    }
    await _preparing
        .putIfAbsent(id, () async {
          // Use the same Web Crypto vault as a regular device. The temporary
          // account has no reusable name, password or recovery credential.
          final packet = await vault({
            'op': 'create',
            'username': 'demo_${world.uuid().substring(0, 8)}',
            'password': world.uuid(),
          });
          _check(viewer);
          if (!world.exampleSessions.containsKey(id)) {
            final key = packet['local'] as String;
            final pub = (packet['vault'] as Json)['pub'] as String;
            world.exampleSessions[id] = key;
            world.publicKeys[id] = pub;
            persist();
          }
        })
        .whenComplete(() {
          _preparing.remove(id);
        });
    _check(viewer);
  }

  Future<Json> _route(http.BaseRequest request) async {
    final uri = request.url;
    final viewer = world.viewer;
    _check(viewer);
    if (!const {'GET', 'POST'}.contains(request.method) ||
        !const {
          '/api/community',
          '/api/direct',
          '/api/account',
        }.contains(uri.path) ||
        request.headers.containsKey('X-Ghareeb-Session')) {
      throw const CommunityError('gh_forbidden');
    }
    final writing = request.method == 'POST';
    final data = writing
        ? jsonDecode(utf8.decode(await request.finalize().toBytes())) as Json
        : <String, dynamic>{};
    _check(viewer);
    if (uri.path == '/api/account' && writing) {
      final result = world.accountAction(data);
      persist();
      return result;
    }
    if (uri.path == '/api/community') {
      if (!writing) return world.snapshot();
      if (data['op'] == 'join') {
        world.join(data);
      } else {
        world.mutate(data);
      }
      persist();
      return {'ok': true};
    }
    if (uri.path == '/api/direct') {
      if (viewer.isEmpty || request.headers['X-Ghareeb-Viewer'] != viewer) {
        throw const CommunityError('gh_session');
      }
      final peer = request.headers['X-Ghareeb-Peer'];
      final page = request.headers['X-Ghareeb-Before'];
      final before = int.tryParse(page ?? '');
      if (page != null && (before == null || before <= 0)) {
        throw const CommunityError('gh_invalid');
      }
      if (peer != null && world.mutual(viewer, peer)) {
        await Future.wait([_ready(viewer, viewer), _ready(peer, viewer)]);
      }
      _check(viewer);
      final out = world.direct(
        peer,
        before: before,
        write: writing ? data : null,
      );
      if (writing) persist();
      return out;
    }
    throw const CommunityError('gh_invalid');
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    http.StreamedResponse reply(Json data, int status) => http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(data))),
      status,
      request: request,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
    try {
      return reply(await _route(request), 200);
    } on CommunityError catch (e) {
      return reply({'error': e.code}, 400);
    } catch (_) {
      return reply({'error': 'gh_invalid'}, 400);
    }
  }
}
