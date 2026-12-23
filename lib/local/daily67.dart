part of 'world.dart';

/// A daily note is not a permanent post or a curated profile highlight.
/// Only the current note from a member is retained. Expiry uses wall time.
extension LocalDaily67 on LocalWorld {
  int get _currentDayTime => (clock ?? DateTime.now()).millisecondsSinceEpoch;

  void eraseDaily67(String member) {
    daily67.remove(member);
    daily67.remove('mute:$member');
    daily67.remove('topics:$member');
    for (final list in daily67.values.whereType<List<dynamic>>()) {
      list.removeWhere((id) => id == member);
    }
  }

  List<String> _dailyMembers(String key) => daily67[key] is List
      ? (daily67[key] as List).whereType<String>().toList()
      : <String>[];

  void _expireNotes() {
    final time = _currentDayTime;
    daily67.removeWhere((member, row) {
      if (member.startsWith('mute:') || member.startsWith('topics:')) {
        return false;
      }
      if (!members.containsKey(member) ||
          row is! Json ||
          row['member'] != member ||
          row['id'] is! String ||
          !_actionUuid.hasMatch(row['id'] as String) ||
          row['start'] is! int ||
          row['body'] is! String) {
        return true;
      }
      final age = time - (row['start'] as int);
      if (age < 0 || age >= Duration.millisecondsPerDay) return true;
      try {
        final text = _postText(row['body']);
        return text != row['body'] || text.runes.length > 240;
      } on CommunityError {
        return true;
      }
    });
  }

  void dailyAction67(Json input) {
    _expireNotes();
    switch (input['task']) {
      case 'post':
        guardSafety67('publish', input);
        final body = _postText(input['body']);
        if (body.runes.length > 240 || body.trim().runes.length < 6) {
          throw const CommunityError('gh_invalid');
        }
        if (daily67[viewer] != null) throw const CommunityError('gh_taken');
        daily67[viewer] = <String, dynamic>{
          'member': viewer,
          'id': uuid(),
          'start': _currentDayTime,
          'body': body,
        };
      case 'delete':
        if ((daily67[viewer] as Json?)?['id'] != _actionId(input['id'])) {
          throw const CommunityError('gh_missing');
        }
        daily67.remove(viewer);
      case 'mute':
        final peer = _actionId(input['member']);
        if (peer == viewer ||
            !members.containsKey(peer) ||
            blocked(peer, viewer)) {
          throw const CommunityError('gh_missing');
        }
        final set = _dailyMembers('mute:$viewer').toSet();
        if (_actionEnabled(input)) {
          set.add(peer);
        } else {
          set.remove(peer);
        }
        daily67['mute:$viewer'] = set.toList();
      case 'topic':
        final topic = input['topic'];
        if (topic is! String || !topicIds.contains(topic)) {
          throw const CommunityError('gh_invalid');
        }
        final selected = _dailyMembers('topics:$viewer').toSet();
        if (_actionEnabled(input)) {
          selected.add(topic);
        } else {
          selected.remove(topic);
        }
        daily67['topics:$viewer'] = selected.toList();
      default:
        throw const CommunityError('gh_invalid');
    }
  }

  Json dailyView67() {
    _expireNotes();
    final mute = _dailyMembers(
      'mute:$viewer',
    ).where((p) => members.containsKey(p) && !blocked(viewer, p)).toSet();
    final notes = <Json>[];
    for (final member in members.keys) {
      if (blocked(viewer, member) || mute.contains(member)) continue;
      final row = daily67[member];
      if (row is! Json) continue;
      notes.add({
        for (final k in ['member', 'id', 'start', 'body']) k: row[k],
      });
    }
    notes.sort((a, b) => (b['start'] as int).compareTo(a['start'] as int));
    return {
      'notes': notes,
      'muted': mute.toList(),
      'topics': _dailyMembers(
        'topics:$viewer',
      ).where(topicIds.contains).toSet().toList(),
    };
  }
}
