part of 'world.dart';

// These are local cohorts, independent of public posts and the encrypted DM
// transport. A new follow pair or friendship can never recover an old audience.
Iterable<Json> _tieRows(Object? value) =>
    value is List ? value.whereType<Json>() : const [];
bool _tieId(Object? value) =>
    value is String && value.length == 36 && _actionUuid.hasMatch(value);
bool _tieTime(Object? value) =>
    value is String && DateTime.tryParse(value) != null;
String? _tieText(Object? value, int length) {
  try {
    return screenDemoText(demoBody(value, length));
  } on CommunityError {
    return null;
  }
}

class _Ties {
  _Ties(this.world, {String? removed}) {
    bool member(Object? id) =>
        id != removed && _tieId(id) && world.members.containsKey(id);
    for (final row in _tieRows(world.ties67['links'])) {
      final id = row['id'], a = row['from'], b = row['to'];
      if (!_tieId(id) ||
          !member(a) ||
          !member(b) ||
          a == b ||
          row['ok'] is! bool ||
          row['channel'] is! String ||
          row['channel'] != channels(a as String)[b] ||
          links.containsKey(id) ||
          pair(a, b as String) != null) {
        continue;
      }
      links[id as String] = {
        'id': id,
        'from': a,
        'to': b,
        'channel': row['channel'],
        'ok': row['ok'],
        'mine': row['mine'] == true,
        'theirs': row['theirs'] == true,
      };
    }
    for (final row in _tieRows(world.ties67['rooms'])) {
      final id = row['id'], owner = row['owner'], mode = row['mode'];
      if (!_tieId(id) ||
          !member(owner) ||
          rooms.containsKey(id) ||
          !_tieTime(row['at']) ||
          !const {'group', 'friends', 'close'}.contains(mode)) {
        continue;
      }
      final group = mode == 'group';
      final text = _tieText(row['text'], group ? 48 : 600);
      if (text == null) continue;
      final access = <String, Json>{};
      for (final item in _tieRows(row['audience'])) {
        final who = item['member'];
        if (!member(who) || who == owner || item['joined'] is! bool) continue;
        final link = pair(owner as String, who as String);
        if (link == null ||
            link['ok'] != true ||
            link['id'] != item['link'] ||
            (mode == 'close' && !close(link, owner))) {
          continue;
        }
        access[who] = {
          'member': who,
          'link': link['id'],
          'joined': item['joined'],
        };
      }
      // When two guests clash, the blocker leaves. Never surface either
      // participant or quoted content to a person they have blocked.
      if (group) {
        for (final block in world.blocks) {
          if (access.containsKey(block['member'])) {
            access.remove(block['actor']);
          }
        }
      }
      if (access.isEmpty) continue;
      final accepted = {
        owner,
        ...access.keys.where((key) => access[key]!['joined'] == true),
      };
      final records = <String, Json>{};
      if (group) {
        for (final line in _tieRows(row['lines'])) {
          final key = line['id'], reply = line['reply'];
          if (!_tieId(key) ||
              records.containsKey(key) ||
              !_tieTime(line['at']) ||
              !accepted.contains(line['actor']) ||
              (reply != null && !records.containsKey(reply))) {
            continue;
          }
          final body = _tieText(line['body'], 600);
          if (body == null) continue;
          records[key as String] = {
            'id': key,
            'actor': line['actor'],
            'at': line['at'],
            'body': body,
            if (reply != null) 'reply': reply,
          };
        }
      }
      rooms[id as String] = {
        'id': id,
        'mode': mode,
        'owner': owner,
        'at': row['at'],
        'text': text,
        'audience': access.values.toList(),
        'lines': records.values.toList(),
      };
    }
  }

  final LocalWorld world;
  final links = <String, Json>{};
  final rooms = <String, Json>{};
  final _channels = <String, Map<String, String>>{};
  Map<String, String> channels(String who) =>
      _channels.putIfAbsent(who, () => world._directChannels(who));
  String get me => world.viewer;
  Json? pair(String a, String b) => links.values
      .where(
        (e) =>
            (e['from'] == a && e['to'] == b) ||
            (e['from'] == b && e['to'] == a),
      )
      .firstOrNull;
  bool close(Json link, String who) =>
      link[link['from'] == who ? 'mine' : 'theirs'] == true;
  void save() {
    world.ties67
      ..clear()
      ..addAll({
        'links': links.values.toList(),
        'rooms': rooms.values.toList(),
      });
  }

  Json view() {
    final peers = <Json>[];
    final spaces = <Json>[];
    var pending = 0;
    for (final who in channels(me).keys) {
      final edge = pair(me, who);
      final state = edge == null
          ? 'none'
          : edge['ok'] == true
          ? 'friend'
          : edge['from'] == me
          ? 'sent'
          : 'received';
      if (state == 'received') pending++;
      peers.add({
        'member': who,
        'state': state,
        if (edge != null) 'link': edge['id'],
        if (edge != null && state == 'friend') 'close': close(edge, me),
      });
    }
    for (final room in rooms.values) {
      final audience = _tieRows(room['audience']);
      final self = audience.where((e) => e['member'] == me).firstOrNull;
      if (room['owner'] != me && self == null) continue;
      final group = room['mode'] == 'group';
      final invited = group && self?['joined'] == false;
      if (invited) pending++;
      spaces.add({
        'id': room['id'],
        'owner': room['owner'],
        'text': room['text'],
        'at': room['at'],
        // Readers never see someone else's close-friends list or recipient set.
        'mode': group || room['owner'] == me ? room['mode'] : 'friends',
        if (group) ...{
          'invited': invited,
          'members': [
            room['owner'],
            for (final item in audience)
              if (item['joined'] == true) item['member'],
          ],
          if (!invited)
            'lines': [
              for (final l in _tieRows(room['lines'])) {...l},
            ],
        },
      });
    }
    return {
      'peers': peers,
      'rooms': spaces.reversed.toList(),
      'pending': pending,
    };
  }

  void change(Json input) {
    final verb = input['action'];
    if (!const {'remove', 'leave', 'withdraw'}.contains(verb)) {
      world.guardSafety67('send');
    }
    switch (verb) {
      case 'request':
      case 'accept':
      case 'remove':
      case 'close':
        final other = _actionId(input['member']);
        final channel = channels(me)[other];
        if (channel == null || other == me) {
          throw const CommunityError('gh_missing');
        }
        final current = pair(me, other);
        if (verb == 'request') {
          if (current != null) return;
          final id = world.uuid();
          links[id] = {
            'id': id,
            'from': me,
            'to': other,
            'channel': channel,
            'ok': false,
            'mine': false,
            'theirs': false,
          };
          return;
        }
        if (current == null || current['id'] != _actionId(input['link'])) {
          throw const CommunityError('gh_missing');
        }
        if (verb == 'accept') {
          if (current['to'] != me) throw const CommunityError('gh_forbidden');
          current['ok'] = true;
        } else if (verb == 'remove') {
          links.remove(current['id']);
        } else {
          if (current['ok'] != true) throw const CommunityError('gh_forbidden');
          current[current['from'] == me ? 'mine' : 'theirs'] = _actionEnabled(
            input,
          );
        }
      case 'create':
        final id = _actionId(input['id']);
        final mode = input['mode'];
        if (!const {'group', 'friends', 'close'}.contains(mode)) {
          throw const CommunityError('gh_invalid');
        }
        final group = mode == 'group';
        final text = screenDemoText(demoBody(input['text'], group ? 48 : 600));
        if (rooms.containsKey(id)) {
          if (rooms[id]!['owner'] == me && rooms[id]!['text'] == text) return;
          throw const CommunityError('gh_invalid');
        }
        if (rooms.values.where((r) => r['owner'] == me).length >= 60) {
          throw const CommunityError('gh_limit');
        }
        final participants = input['audience'];
        if (participants is! List ||
            participants.isEmpty ||
            participants.length > 80) {
          throw const CommunityError('gh_invalid');
        }
        final audience = <String, Json>{};
        for (final raw in participants) {
          if (raw is! Json) throw const CommunityError('gh_invalid');
          final who = _actionId(raw['member']);
          final edge = pair(me, who);
          if (edge == null ||
              edge['id'] != _actionId(raw['link']) ||
              edge['ok'] != true ||
              (mode == 'close' && !close(edge, me)) ||
              (group && audience.keys.any((id) => world.blocked(id, who)))) {
            throw const CommunityError('gh_missing');
          }
          audience[who] = {'member': who, 'link': edge['id'], 'joined': !group};
        }
        rooms[id] = {
          'id': id,
          'owner': me,
          'text': text,
          'mode': mode,
          'at': world.now(),
          'audience': audience.values.toList(),
          'lines': <Json>[],
        };
      case 'join':
      case 'leave':
      case 'send':
      case 'withdraw':
        final key = _actionId(input['room']);
        final room = rooms[key];
        if (room == null) throw const CommunityError('gh_missing');
        final audience = room['audience'] as List<Json>;
        final self = audience.where((e) => e['member'] == me).firstOrNull;
        final group = room['mode'] == 'group';
        if (verb == 'leave') {
          if (room['owner'] == me) {
            rooms.remove(key);
            return;
          }
          audience.remove(self);
          return;
        }
        if (!group) throw const CommunityError('gh_invalid');
        if (verb == 'join' && self != null) {
          self['joined'] = true;
          return;
        }
        if (room['owner'] != me && self?['joined'] != true) {
          throw const CommunityError('gh_forbidden');
        }
        final lines = room['lines'] as List<Json>;
        final id = _actionId(input['id']);
        final old = lines.where((l) => l['id'] == id).firstOrNull;
        if (verb == 'withdraw') {
          if (old == null || old['actor'] != me) {
            throw const CommunityError('gh_forbidden');
          }
          lines.remove(old);
          return;
        }
        if (verb != 'send') throw const CommunityError('gh_invalid');
        final body = screenDemoText(demoBody(input['body'], 600));
        final reply = input['reply'];
        if (reply != null && !lines.any((l) => l['id'] == reply)) {
          throw const CommunityError('gh_missing');
        }
        if (old != null) {
          if (old['actor'] == me &&
              old['body'] == body &&
              old['reply'] == reply) {
            return;
          }
          throw const CommunityError('gh_invalid');
        }
        if (lines.length >= 300) throw const CommunityError('gh_limit');
        lines.add({
          'id': id,
          'actor': me,
          'at': world.now(),
          'body': body,
          if (reply != null) 'reply': reply,
        });
      default:
        throw const CommunityError('gh_invalid');
    }
  }
}

extension LocalTies67 on LocalWorld {
  void tiesAction67(Json input) {
    if (!members.containsKey(viewer) ||
        (input.containsKey('viewer') && input['viewer'] != viewer)) {
      throw const CommunityError('gh_session');
    }
    final state = _Ties(this);
    state.change(input);
    state.save();
    if (const {
      'remove',
      'close',
      'leave',
      'withdraw',
    }.contains(input['action'])) {
      pruneTies67();
    }
  }

  Json tiesView67() => members.containsKey(viewer) ? _Ties(this).view() : {};
  void pruneTies67() => _Ties(this).save();
  void removeTies67(String member) => _Ties(this, removed: member).save();
}
