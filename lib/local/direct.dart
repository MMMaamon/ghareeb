part of 'world.dart';

final _dmHex = RegExp(r'^[0-9a-f]+$');
const _directCare = {'heard', 'withYou', 'thanks', 'warmth'};

bool _validBox(Object? value) =>
    value is String &&
    value.length >= 58 &&
    value.length <= 9656 &&
    value.length.isEven &&
    _dmHex.hasMatch(value);

/// A recipient's report is private. The sender still sees their outgoing
/// message and can withdraw it. Neither participant can revive a tombstone.
bool _visibleDirect(Json row, String viewer) =>
    _validBox(row['box']) &&
    (row['actor'] == viewer ||
        (row['member'] == viewer && row['reason'] == null));

bool _unreadDirect(Json row, String viewer) =>
    row['member'] == viewer &&
    row['seen'] != true &&
    _visibleDirect(row, viewer);

int _dmTime(Json row) =>
    DateTime.parse(row['created_at'] as String).millisecondsSinceEpoch;

/// The same inbox, history and receipt contract as the community server.
/// The device vault seals text before this boundary, and only the currently
/// selected conversation can retrieve a contact key or sealed envelope.
extension LocalDirect on LocalWorld {
  // The channel is bound to both follow IDs, in order of the participants'
  // stable IDs. A new mutual follow cannot restore the previous channel.
  Map<String, String> _directChannels(String actor) {
    if (!members.containsKey(actor)) {
      return const {};
    }
    final outgoing = <String, String>{}, incoming = <String, String>{};
    for (final follow in follows) {
      if (follow['actor'] == actor) {
        outgoing[follow['member'] as String] = follow['id'] as String;
      } else if (follow['member'] == actor) {
        incoming[follow['actor'] as String] = follow['id'] as String;
      }
    }
    final channels = <String, String>{};
    for (final target in outgoing.keys) {
      if (!incoming.containsKey(target) ||
          !members.containsKey(target) ||
          blocked(actor, target)) {
        continue;
      }
      final ids = [outgoing[target]!, incoming[target]!];
      channels[target] = (actor.compareTo(target) < 0 ? ids : ids.reversed)
          .join(':');
    }
    return channels;
  }

  bool hasUnread(String member) {
    final channels = _directChannels(member);
    return channels.isNotEmpty &&
        messages.any(
          (row) =>
              _unreadDirect(row, member) &&
              row['channel'] != null &&
              row['channel'] == channels[row['actor']],
        );
  }

  Json _inbox(Map<String, String> channels) {
    final latest = <String, int>{};
    final alerts = <String>{};
    for (final row in messages) {
      if (!_visibleDirect(row, viewer)) {
        continue;
      }
      final other =
          (row['actor'] == viewer ? row['member'] : row['actor']) as String;
      if (!channels.containsKey(other) || row['channel'] != channels[other]) {
        continue;
      }
      final time = _dmTime(row);
      if (time > (latest[other] ?? -1)) {
        latest[other] = time;
      }
      if (_unreadDirect(row, viewer)) {
        alerts.add(other);
      }
    }
    final people = channels.keys.toList()
      ..sort((a, b) {
        final newer = (latest[b] ?? -1).compareTo(latest[a] ?? -1);
        return newer == 0 ? a.compareTo(b) : newer;
      });
    return {
      'viewer': viewer,
      'conversations': [
        for (final person in people.take(250))
          <String, dynamic>{
            'member': person,
            'lastAt': latest.containsKey(person)
                ? DateTime.fromMillisecondsSinceEpoch(
                    latest[person]!,
                    isUtc: true,
                  ).toIso8601String()
                : null,
            'unread': alerts.contains(person),
          },
      ],
    };
  }

  String _contact(String member) {
    final self = publicKeys[viewer];
    final peer = publicKeys[member];
    if (self == null ||
        self.isEmpty ||
        peer == null ||
        peer.isEmpty ||
        self == peer) {
      throw const CommunityError('gh_key');
    }
    return peer;
  }

  // Store personal preferences on one's own outgoing follow. Removing that
  // follow also clears its settings. The feed never projects these fields.
  Json _settingsFor(String from, String to) => follows.firstWhere(
    (edge) => edge['actor'] == from && edge['member'] == to,
  );

  bool _quiet(Json edge) {
    final until = edge['dmPauseUntil'];
    return until is int &&
        until > (clock ?? DateTime.now()).millisecondsSinceEpoch;
  }

  bool _paused(String member) =>
      _quiet(_settingsFor(viewer, member)) ||
      _quiet(_settingsFor(member, viewer));

  Json direct(String? peer, {int? before, Json? write}) {
    if (!members.containsKey(viewer)) {
      throw const CommunityError('gh_login');
    }
    if (write != null &&
        (write['viewer'] != viewer ||
            (peer != null && peer != write['member']))) {
      throw const CommunityError('gh_session');
    }
    final channels = _directChannels(viewer);
    if (peer == null && write == null) {
      return _inbox(channels);
    }
    final member = _actionId(peer ?? write?['member']);
    final channel = channels[member];
    if (channel == null) {
      throw const CommunityError('gh_forbidden');
    }
    if (write != null) {
      _updateDirect(write, member, channel);
      return {'ok': true};
    }
    if (before != null && (before < 0 || before > 999999999999999)) {
      throw const CommunityError('gh_invalid');
    }
    final pub = _contact(member);
    // The local store is append-only in monotonically increasing time order.
    // Read backwards and stop at the first page rather than sorting history
    // on every foreground refresh.
    final rows = messages.reversed.where(
      (row) => row['channel'] == channel && _visibleDirect(row, viewer),
    );
    final latestMine = rows.where((row) => row['actor'] == viewer).firstOrNull;
    // A cursor selects rows strictly older than the last item of the
    // previous page. Only the latest outgoing message carries a receipt.
    final page = rows
        .where((row) => before == null || _dmTime(row) < before)
        .take(81)
        .toList(growable: false);
    final mine = _settingsFor(viewer, member);
    final other = _settingsFor(member, viewer);
    // Resolve only visible references for this page and this channel. A
    // withdrawal or a local report removes the quote without deleting the
    // reply. A quote is never stored as a second copy of the original text.
    final requested = page.map((r) => r['replyTo']).whereType<String>().toSet();
    final sources = <String, Json>{};
    if (requested.isNotEmpty) {
      for (final row in rows) {
        if (requested.remove(row['id'])) {
          sources[row['id'] as String] = row;
          if (requested.isEmpty) break;
        }
      }
    }
    return {
      'viewer': viewer,
      'member': member,
      'channel': channel,
      'pub': pub,
      'receipts': mine['privateReads'] != true,
      'paused': _quiet(mine) || _quiet(other),
      'pausedByMe': _quiet(mine),
      'before': page.length > 80 ? _dmTime(page[79]) : null,
      'messages': [
        for (final row in page.take(80))
          <String, dynamic>{
            'id': row['id'],
            'mine': row['actor'] == viewer,
            'box': row['box'],
            'createdAt': row['created_at'],
            'unread': _unreadDirect(row, viewer),
            if (identical(row, latestMine))
              'seen':
                  row['seen'] == true &&
                  row['readInPrivate'] != true &&
                  other['privateReads'] != true,
            if (_directCare.contains(row['care'])) 'care': row['care'],
            if (sources[row['replyTo']] case final Json source)
              if (_dmTime(source) < _dmTime(row))
                'reply': <String, dynamic>{
                  'id': source['id'],
                  'mine': source['actor'] == viewer,
                  'before': _dmTime(source) + 1,
                },
          },
      ],
    };
  }

  void _updateDirect(Json input, String member, String channel) {
    final op = input['op'];
    if (const {'pause', 'receipts', 'care'}.contains(op) &&
        input['channel'] != channel) {
      throw const CommunityError('gh_forbidden');
    }
    if (op == 'pause' || op == 'receipts') {
      final mine = _settingsFor(viewer, member);
      final enabled = _actionEnabled(input);
      if (op == 'receipts') {
        mine['privateReads'] = !enabled;
      } else if (!enabled) {
        mine.remove('dmPauseUntil');
      } else if (!_quiet(mine)) {
        mine['dmPauseUntil'] = (clock ?? DateTime.now())
            .add(const Duration(hours: 1))
            .millisecondsSinceEpoch;
      }
      return;
    }
    final id = _actionId(input['id']);
    final prior = messages.where((m) => m['id'] == id).firstOrNull;
    if (op == 'send') {
      final box = input['box'];
      final reply = input['replyTo'] == null
          ? null
          : _actionId(input['replyTo']);
      if (input.containsKey('body') || !_validBox(box)) {
        throw const CommunityError('gh_invalid');
      }
      if (input['channel'] != channel) {
        throw const CommunityError('gh_forbidden');
      }
      _contact(member);
      if (prior != null) {
        if (prior['channel'] == channel &&
            prior['actor'] == viewer &&
            prior['member'] == member &&
            prior['replyTo'] == reply &&
            prior['box'] == box) {
          return;
        }
        throw const CommunityError('gh_invalid');
      }
      if (_paused(member)) throw const CommunityError('gh_dm_pause');
      if (reply != null &&
          !messages.any(
            (row) =>
                row['channel'] == channel &&
                row['id'] == reply &&
                _visibleDirect(row, viewer),
          )) {
        throw const CommunityError('gh_missing');
      }
      guardSafety67('send', {'member': member});
      final created = now();
      final time = DateTime.parse(created).millisecondsSinceEpoch;
      var recent = 0;
      for (final row in messages.reversed) {
        if (_dmTime(row) <= time - 600000) {
          break;
        }
        // Withdrawn and disconnected messages still count for the sender.
        if (row['actor'] == viewer) {
          recent++;
        }
        if (recent >= 30) {
          throw const CommunityError('gh_limit');
        }
      }
      messages.add({
        'id': id,
        'actor': viewer,
        'member': member,
        'channel': channel,
        'box': box,
        if (reply != null) 'replyTo': reply,
        'created_at': created,
      });
      return;
    }
    if (!const {'withdraw', 'report', 'seen', 'care'}.contains(op) ||
        (op == 'report' &&
            !const {'privacy', 'abuse', 'spam'}.contains(input['reason']))) {
      throw const CommunityError('gh_invalid');
    }
    if (prior == null ||
        prior['channel'] != channel ||
        !_visibleDirect(prior, viewer)) {
      throw const CommunityError('gh_missing');
    }
    if (op == 'withdraw') {
      if (prior['actor'] != viewer) {
        throw const CommunityError('gh_missing');
      }
      prior['box'] = null;
      prior.remove('care');
      prior.remove('replyTo');
      return;
    }
    if (prior['member'] != viewer) {
      throw const CommunityError('gh_missing');
    }
    if (op == 'report') {
      prior['reason'] = input['reason'];
      return;
    }
    if (op == 'care') {
      final value = input['care'];
      if (!input.containsKey('care') ||
          (value != null && !_directCare.contains(value))) {
        throw const CommunityError('gh_invalid');
      }
      if (value == null) {
        prior.remove('care');
      } else {
        if (_paused(member)) throw const CommunityError('gh_dm_pause');
        guardSafety67('impact', {'kind': value});
        prior['care'] = value;
      }
      return;
    }
    var changed = false;
    final until = _dmTime(prior);
    final hidden = _settingsFor(viewer, member)['privateReads'] == true;
    for (final row in messages) {
      if (row['channel'] == channel &&
          _unreadDirect(row, viewer) &&
          _dmTime(row) <= until) {
        row['seen'] = true;
        // Re-enabling receipts must not reveal messages read privately.
        if (hidden) row['readInPrivate'] = true;
        changed = true;
      }
    }
    if (!changed) {
      throw const CommunityError('gh_missing');
    }
  }
}
