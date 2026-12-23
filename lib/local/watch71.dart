part of 'world.dart';

/// Follow one public answer, never its author or the rest of their posts.
/// Bind to the original writer, timestamp, target and thread. No post body,
/// alert content or other account's watch list is stored in the record.
extension LocalWatch71 on LocalWorld {
  void watchAction71(Json input) {
    final id = _actionId(input['post']);
    final enabled = _actionEnabled(input);
    final key = '$viewer:$id';
    final record = watch71[key];
    final old = record is Json ? record : null;
    if (input.containsKey('previous') && input['previous'] != old?['changed']) {
      throw const CommunityError('gh_missing');
    }
    final choice = input['choice'] ?? 'follow';
    if (choice == 'follow' && !enabled) {
      watch71.remove(key);
      return;
    }
    final view = _LocalFeedView(this, viewer);
    final item = view._visible[id];
    if (item == null ||
        item['parent_id'] == null ||
        !view._contextVisible(id, item['author_id'] as String)) {
      throw const CommunityError('gh_missing');
    }
    if (choice == 'mute') {
      if (old == null || !view._validBranch71(key, old)) {
        throw const CommunityError('gh_missing');
      }
      if (old['muted'] != enabled) {
        old['muted'] = enabled;
        old['changed'] = now();
      }
      return;
    }
    if (choice != 'follow') throw const CommunityError('gh_invalid');
    if (old != null && view._validBranch71(key, old)) return;
    if (watch71.values
            .whereType<Json>()
            .where((r) => r['actor'] == viewer)
            .length >=
        80) {
      throw const CommunityError('gh_limit');
    }
    final at = now();
    watch71[key] = <String, dynamic>{
      'actor': viewer,
      'post': id,
      'parent': item['parent_id'],
      'target': item['reply_to'],
      'speaker': item['author_id'],
      'written': item['created_at'],
      'created_at': at,
      'changed': at,
      'muted': false,
    };
  }

  // A lost anchor or predecessor must not silently revive after unblocking.
  // Evaluate every private subscription in its own account's scope.
  void pruneWatch71() {
    if (watch71.isEmpty) return;
    final views = <String, _LocalFeedView>{};
    watch71.removeWhere((key, value) {
      if (value is! Json || value['actor'] is! String) return true;
      final actor = value['actor'] as String;
      if (!members.containsKey(actor)) return true;
      final view = views.putIfAbsent(actor, () {
        final scope = actor == viewer
            ? this
            : (LocalWorld._side(_records)..viewer = actor);
        return _LocalFeedView(scope, actor);
      });
      return !view._validBranch71(key, value);
    });
  }

  void eraseWatch71(String member) {
    watch71.removeWhere(
      (key, r) => r is! Json || r['actor'] == member || r['speaker'] == member,
    );
  }
}

extension _BranchActivity71 on _LocalFeedView {
  bool _validBranch71(String key, Json row) {
    final post = row['post'],
        since = row['created_at'],
        changed = row['changed'];
    if (post is! String ||
        row['actor'] != me ||
        key != '$me:$post' ||
        since is! String ||
        changed is! String ||
        row['muted'] is! bool) {
      return false;
    }
    final target = _visible[post];
    if (target == null ||
        target['kind'] != 'reply' ||
        target['parent_id'] == null ||
        target['author_id'] != row['speaker'] ||
        target['parent_id'] != row['parent'] ||
        target['reply_to'] != row['target'] ||
        target['created_at'] != row['written']) {
      return false;
    }
    final start = DateTime.tryParse(since), latest = DateTime.tryParse(changed);
    return start != null &&
        latest != null &&
        !latest.isBefore(start) &&
        start.isAfter(DateTime.parse(target['created_at'] as String)) &&
        _contextVisible(post, target['author_id'] as String);
  }

  Json _branchActivity71(List<Json> posts) {
    if (world.watch71.isEmpty) return const {};
    final watched = <String, Json>{};
    final roots = <String>{};
    for (final record in world.watch71.entries) {
      final value = record.value;
      if (value is Json && _validBranch71(record.key, value)) {
        watched[value['post'] as String] = {
          'actor': me,
          'created_at': value['created_at'],
          'changed': value['changed'],
          'muted': value['muted'],
        };
        roots.add(value['parent'] as String);
      }
    }
    if (watched.isEmpty) return const {};
    // Ordinary direct replies and whole-thread notices have priority. Only
    // the nearest eligible watch receives an alert if subscriptions overlap.
    final existing = {for (final event in _activity) event['id']};
    for (final row in posts) {
      final actor = row['author_id'] as String;
      final id = row['id'] as String;
      if (actor == me ||
          existing.contains(id) ||
          !roots.contains(row['parent_id']) ||
          row['reply_to'] == null ||
          !_contextVisible(id, actor)) {
        continue;
      }
      var parent = _target(row);
      while (parent != null && parent['parent_id'] != null) {
        final branch = parent['id'] as String;
        final follow = watched[branch];
        if (follow != null && _LocalFeedView._timeCompare(row, follow) > 0) {
          _activity.add({
            'id': id,
            'post': id,
            'actor': actor,
            'kind': 'branch71',
            'branch': branch,
            'created_at': row['created_at'],
          });
          break;
        }
        parent = _target(parent);
      }
    }
    return watched;
  }
}
