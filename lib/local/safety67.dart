part of 'world.dart';

const _safetyPrefs69 = {
  'followers',
  'invites',
  'limitedReplies',
  'quietReplies',
  'quietReactions',
  'quietFollowing',
  'quietWatch',
};

/// Local moderation is a rehearsal for the four fictional personas only.
/// A reporter may act on their own cases only. A decision is bound to one
/// report and one original turn. Feed, search and quote lookups all use
/// [LocalWorld.visible]. No message or credential is part of this projection.
extension LocalSafety67 on LocalWorld {
  bool mutedInvites67(String member) => safety67['invites:$member'] == true;

  Json? _case67(String id) {
    final value = safety67['case:$id'];
    if (value is! Json ||
        value['post'] != id ||
        !examples.contains(value['speaker']) ||
        !examples.contains(value['reviewer']) ||
        value['speaker'] == value['reviewer'] ||
        value['until'] is! int ||
        !const {
          'referred',
          'closed',
          'hidden',
          'appealed',
          'restored',
          'kept',
        }.contains(value['status']) ||
        posts[id]?['author_id'] != value['speaker'] ||
        posts[id]?['created_at'] != value['written'] ||
        !reports.any(
          (r) =>
              r['id'] == value['report'] &&
              r['post'] == id &&
              r['actor'] == value['reviewer'],
        )) {
      return null;
    }
    if (value['status'] == 'referred' && value['separate'] != true) {
      return null;
    }
    if (value['separate'] == true) {
      final a = value['speaker'], b = value['reviewer'];
      final first = value['first'], next = value['next'];
      bool independent(Object? who) =>
          examples.contains(who) && who != a && who != b;
      if (value['status'] != 'referred' && !independent(first)) return null;
      if (const {'kept', 'restored'}.contains(value['status']) &&
          (!independent(next) || first == next)) {
        return null;
      }
    }
    return value;
  }

  // Recompute assignment at the instant of the write. The reporter, author,
  // people who also reported this post and the first reviewer on appeal are
  // never eligible. A missing impartial reviewer leaves the case pending.
  String? _assign69(Json decision) {
    if (decision['separate'] != true ||
        !const {'referred', 'appealed'}.contains(decision['status'])) {
      return null;
    }
    final speaker = decision['speaker'] as String;
    final reporter = decision['reviewer'] as String;
    final id = decision['post'] as String;
    final parent = posts[id]?['parent_id'];
    return examples
        .where(
          (person) =>
              members.containsKey(person) &&
              person != speaker &&
              person != reporter &&
              person != decision['first'] &&
              !blocked(person, speaker) &&
              !blocked(person, reporter) &&
              !reports.any((r) => r['actor'] == person && r['post'] == id) &&
              (parent == null || parent is String && visible(person, parent)) &&
              !_paused67(person),
        )
        .firstOrNull;
  }

  bool hiddenSafety67(Object? id) =>
      id is String &&
      const {'hidden', 'appealed', 'kept'}.contains(_case67(id)?['status']);

  bool _paused67([String? actor]) {
    final person = actor ?? viewer;
    if (!examples.contains(person)) return false;
    final time = (clock ?? DateTime.now()).millisecondsSinceEpoch;
    for (final value in safety67.values.whereType<Json>()) {
      final post = value['post'];
      if (value['speaker'] == person &&
          post is String &&
          hiddenSafety67(post) &&
          (_case67(post)!['until'] as int) > time) {
        return true;
      }
    }
    return false;
  }

  void guardReply69(String author) {
    if (viewer != author &&
        safety67['limitedReplies:$author'] == true &&
        !followsMember(author, viewer)) {
      throw const CommunityError('gh_limited_reply');
    }
  }

  void guardSafety67(String op, [Json? input]) {
    if (!const {
          'publish',
          'send',
          'follow',
          'impact',
          'inviteOpinion',
          'thank',
        }.contains(op) ||
        (const {'follow', 'inviteOpinion', 'thank'}.contains(op) &&
            input?['enabled'] == false) ||
        (op == 'impact' && input?['kind'] == null)) {
      return;
    }
    if (_paused67()) throw const CommunityError('gh_paused');
    final requested = input?['member'];
    final peer = requested is String ? requested.toLowerCase() : null;
    if (op == 'follow' &&
        peer is String &&
        !followsMember(viewer, peer) &&
        safety67['followers:$peer'] == true) {
      throw const CommunityError('gh_forbidden');
    }
    final lastMinute = (clock ?? DateTime.now()).subtract(
      const Duration(minutes: 1),
    );
    bool recent(Json row) =>
        DateTime.tryParse('${row['created_at']}')?.isAfter(lastMinute) == true;
    if (op == 'inviteOpinion' && peer is String) {
      if (mutedInvites67(peer)) throw const CommunityError('gh_missing');
      if (_opinionInvites.containsKey((viewer, peer, input?['post']))) return;
      if (_opinionInvites.values
              .where(
                (r) => r['actor'] == viewer && r['member'] == peer && recent(r),
              )
              .length >=
          4) {
        throw const CommunityError('gh_slow');
      }
    }
    if (op == 'publish' &&
        input?['parent'] is String &&
        !posts.containsKey(input?['id']) &&
        input?['body'] is String) {
      final target = input?['replyTo'] ?? input?['parent'];
      final author = posts[target]?['author_id'];
      if (author == null || author == viewer) return;
      if (author is String) guardReply69(author);
      String clean(String raw) =>
          raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      final text = clean(input!['body'] as String);
      final repeated = posts.values.where(
        (row) =>
            row['author_id'] == viewer &&
            row['parent_id'] != null &&
            (row['reply_to'] ?? row['parent_id']) == target &&
            row['intent'] == input['intent'] &&
            row['body'] is String &&
            clean(row['body'] as String) == text &&
            recent(row),
      );
      if (repeated.length >= 3) throw const CommunityError('gh_slow');
    }
  }

  /// Reports may be referred to separate fictional reviewers. Keep the
  /// pre-referral simulation for compatibility with previous local tabs.
  void safetyAction67(Json data) {
    if (!members.containsKey(viewer) ||
        (data.containsKey('viewer') && data['viewer'] != viewer)) {
      throw const CommunityError('gh_session');
    }
    final op = data['choice'];
    if (op == 'savePlace94' || op == 'read94') {
      final receipt = op == 'read94';
      final id = receipt ? data['receipt'] : data['scenario'];
      if (id is! String ||
          id.isEmpty ||
          id.length > 240 ||
          (!receipt && data['enabled'] is! bool)) {
        throw const CommunityError('gh_invalid');
      }
      final key = receipt ? 'read94:$viewer' : 'places94:$viewer';
      final old = (safety67[key] as List? ?? const []).whereType<String>();
      if (receipt) {
        safety67[key] = [id, ...old.where((v) => v != id)].take(80).toList();
      } else {
        final questions = _questions70();
        bool valid(String v) =>
            placeRounds69.containsKey(v) || questions.containsKey(v);
        final kept = old.where((v) => valid(v) && v != id).toList();
        if (data['enabled'] == true) {
          if (!valid(id)) throw const CommunityError('gh_missing');
          if (kept.length >= 100) throw const CommunityError('gh_limit');
          kept.insert(0, id);
        }
        safety67[key] = kept;
      }
      return;
    }
    if (op == 'favorite93') {
      final id = data['member'];
      if (id is! String ||
          id == viewer ||
          !members.containsKey(id) ||
          blocked(viewer, id)) {
        throw const CommunityError('gh_missing');
      }
      final key = 'favorite93:$viewer:$id';
      if (_actionEnabled(data)) {
        if (safety67[key] != true &&
            members.keys
                    .where(
                      (p) =>
                          safety67['favorite93:$viewer:$p'] == true &&
                          !blocked(viewer, p),
                    )
                    .length >=
                50) {
          throw const CommunityError('gh_limit');
        }
        safety67[key] = true;
      } else {
        safety67.remove(key);
      }
      return;
    }
    if (_safetyPrefs69.contains(op)) {
      final key = '$op:$viewer';
      if (_actionEnabled(data)) {
        safety67[key] = true;
      } else {
        safety67.remove(key);
      }
      if (op == 'invites') _revokeLostOpinions();
      return;
    }
    final post = _actionId(data['post']);
    final author = posts[post]?['author_id'];
    if (!examples.contains(viewer) || !examples.contains(author)) {
      throw const CommunityError('gh_missing');
    }
    final current = _case67(post);
    if (op == 'appeal') {
      if (viewer != author ||
          current == null ||
          current['status'] != 'hidden') {
        throw const CommunityError('gh_missing');
      }
      current['status'] = 'appealed';
      current['changed'] = now();
      return;
    }
    if (current?['separate'] == true) {
      if (_assign69(current!) != viewer) {
        throw const CommunityError('gh_missing');
      }
      final appeal = current['status'] == 'appealed';
      final allowed = appeal
          ? const {'restore', 'keep'}
          : const {'close', 'hide', 'pause'};
      if (!allowed.contains(op)) throw const CommunityError('gh_invalid');
      current[appeal ? 'next' : 'first'] = viewer;
      current['status'] = switch (op) {
        'restore' => 'restored',
        'keep' => 'kept',
        'close' => 'closed',
        _ => 'hidden',
      };
      current['changed'] = now();
      if (op == 'pause') {
        current['until'] = (clock ?? DateTime.now())
            .add(const Duration(days: 1))
            .millisecondsSinceEpoch;
      }
      _revokeLostOpinions();
      return;
    }
    final report = reports
        .where((r) => r['actor'] == viewer && r['post'] == post)
        .firstOrNull;
    if (viewer == author || report == null) {
      throw const CommunityError('gh_missing');
    }
    if (op == 'restore' || op == 'keep') {
      if (current == null ||
          current['reviewer'] != viewer ||
          current['status'] != 'appealed') {
        throw const CommunityError('gh_missing');
      }
      current['status'] = op == 'restore' ? 'restored' : 'kept';
      current['changed'] = now();
      return;
    }
    if (current != null ||
        !const {'close', 'hide', 'pause', 'refer'}.contains(op)) {
      throw const CommunityError('gh_invalid');
    }
    safety67['case:$post'] = <String, dynamic>{
      'post': post,
      'speaker': author,
      'written': posts[post]!['created_at'],
      'reviewer': viewer,
      'report': report['id'],
      'status': op == 'refer'
          ? 'referred'
          : op == 'close'
          ? 'closed'
          : 'hidden',
      if (op == 'refer') 'separate': true,
      'changed': now(),
      'until': op == 'pause'
          ? (clock ?? DateTime.now())
                .add(const Duration(days: 1))
                .millisecondsSinceEpoch
          : 0,
    };
    _revokeLostOpinions();
  }

  // A hidden contribution never travels with the regular feed or queue.
  // Read just this public turn after the assigned reviewer explicitly asks.
  String? reviewWords69(String post, String phase) {
    final current = _case67(post);
    if (current == null ||
        phase != current['status'] ||
        _assign69(current) != viewer) {
      return null;
    }
    final words = posts[post]?['body'];
    return words is String ? words : null;
  }

  Json safetyView67() {
    final fictional = examples.contains(viewer);
    final rows = <Json>[], queue = <Json>[];
    if (fictional) {
      for (final r in reports.reversed) {
        final id = r['post'];
        final author = posts[id]?['author_id'];
        if (id is! String ||
            !examples.contains(author) ||
            !examples.contains(r['actor']) ||
            author == r['actor'] ||
            !const {'abuse', 'spam', 'privacy'}.contains(r['reason'])) {
          continue;
        }
        final decision = _case67(id);
        final original = decision?['report'] == r['id'];
        final myReport = r['actor'] == viewer;
        final assigned = original && decision != null
            ? _assign69(decision)
            : null;
        if (assigned == viewer && posts[id]?['body'] is String) {
          queue.add({
            'post': id,
            'status': decision?['status'],
            'date': decision?['changed'],
            'reply': posts[id]?['parent_id'] != null,
            'reason': r['reason'],
          });
        }
        if (!myReport &&
            !(author == viewer &&
                original &&
                !const {'referred', 'closed'}.contains(decision?['status']))) {
          continue;
        }
        rows.add({
          'post': id,
          'mine': myReport,
          'reply': posts[id]?['parent_id'] != null,
          'reason': r['reason'],
          'date': decision?['changed'] ?? r['created_at'],
          if (original && decision?['separate'] == true) ...{
            'separate': true,
            if (assigned == null &&
                const {'referred', 'appealed'}.contains(decision?['status']))
              'waiting': true,
          },
          'status': decision == null
              ? 'pending'
              : original
              ? decision['status']
              : 'closed',
          // After reporting, the turn stays hidden even to the reviewer.
          if (!myReport) 'body': posts[id]?['body'],
        });
      }
    }
    return {
      'examples': fictional,
      'shelf94': true,
      'read94': safety67['read94:$viewer'] ?? const <String>[],
      'places94': [
        for (final v
            in (safety67['places94:$viewer'] as List? ?? const [])
                .whereType<String>())
          if (placeRounds69.containsKey(v) || _questions70().containsKey(v)) v,
      ],
      'favorites93': [
        for (final id in members.keys)
          if (id != viewer &&
              !blocked(viewer, id) &&
              safety67['favorite93:$viewer:$id'] == true)
            id,
      ],
      'paused': _paused67(),
      for (final pref in _safetyPrefs69)
        pref: safety67['$pref:$viewer'] == true,
      'cases': rows,
      'queue': queue,
    };
  }

  /// Called only after confirming deletion and deriving a fresh password
  /// proof with the local vault. The caller then retires the entire scope.
  void eraseOwnLocal67(String owner, Object? proof) {
    final name = account;
    final row = _accounts[name];
    if (name == null ||
        row == null ||
        viewer != owner ||
        viewer.isEmpty ||
        !members.containsKey(owner) ||
        examples.contains(owner) ||
        row['member'] != owner ||
        proof is! String ||
        proof.length != 64 ||
        row['credential'] != proof) {
      throw const CommunityError('gh_login');
    }
    removeTies67(owner);
    eraseDaily67(owner);
    erasePlace69(owner);
    eraseWatch71(owner);
    for (final id
        in posts.keys
            .where((id) => posts[id]?['author_id'] == owner)
            .toList()) {
      _withdrawPost(id);
    }
    for (final value in retiredPosts.values.where(
      (r) => r['author_id'] == owner,
    )) {
      // Preserve a spent ID so an old quote can never attach to new words.
      value.clear();
    }
    for (final rows in [
      follows,
      blocks,
      impacts,
      picks,
      saves,
      later,
      watches,
      reports,
      messages,
    ]) {
      rows.removeWhere(
        (r) =>
            r['actor'] == owner || r['member'] == owner || r['author'] == owner,
      );
    }
    _opinionInvites.removeWhere(
      (k, r) => k.$1 == owner || k.$2 == owner || !posts.containsKey(k.$3),
    );
    for (final pref in _safetyPrefs69) {
      safety67.remove('$pref:$owner');
    }
    safety67.removeWhere(
      (key, _) =>
          key.startsWith('favorite93:$owner:') ||
          (key.startsWith('favorite93:') && key.endsWith(':$owner')),
    );
    safety67.remove('read94:$owner');
    safety67.remove('places94:$owner');
    publicKeys.remove(owner);
    seen.remove(owner);
    members.remove(owner);
    prunePost69();
    pruneWatch71();
    _accounts.remove(name);
    _revokeLostOpinions();
    leave();
  }
}
