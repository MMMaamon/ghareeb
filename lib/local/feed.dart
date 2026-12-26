part of 'world.dart';

extension LocalFeed on LocalWorld {
  /// Recompute each view, including every activity, from the visible records.
  /// A persona change must not reuse a previous member's private state.
  Json feed() {
    if (viewer.isEmpty) return {'signedIn': false};
    final me = members[viewer];
    if (me == null) throw const CommunityError('gh_session');
    return _LocalFeedView(this, viewer).snapshot(me);
  }
}

/// The activity list is a projection, never a separate archive of votes,
/// answers or prompt text. Both the transport and the UI validate against
/// the current, viewer-scoped round, including its exact reply edge.
Map<String, Json> placeEvents70(Json view, String me) {
  Iterable<Json> rows(Object? raw) =>
      raw is List ? raw.whereType<Json>() : const [];
  final rounds = view['rounds'];
  if (rounds is! Json || rounds.isEmpty || me.isEmpty) return const {};
  final answered = view['answered'];
  final voted = answered is List
      ? answered.whereType<String>().toSet()
      : const <String>{};
  final prompts = {
    for (final q in rows(view['prompts']))
      if (q['id'] is String && q['member'] is String && q['prompt'] is String)
        q['id'] as String: q,
  };
  final updates = view['returns'];
  final events = <String, Json>{};
  DateTime? when(Json? row) {
    final date = row?['created_at'];
    return date is String ? DateTime.tryParse(date) : null;
  }

  for (final round in rounds.entries) {
    final scenario = round.key;
    final prompt = prompts[scenario];
    if (prompt == null && !placeRounds69.containsKey(scenario)) continue;
    final owner = prompt?['member'];
    final host = owner == me;
    final choices = rows(round.value);
    final mine = choices.where((r) => r['member'] == me).firstOrNull;
    if (!host && (mine == null || !voted.contains(scenario))) continue;

    void add(Json row, String kind, {Json? after}) {
      final actor = row['member'], id = row['id'];
      final time = when(row);
      final earlier = when(after);
      if (actor is! String ||
          actor == me ||
          id is! String ||
          !_actionUuid.hasMatch(id) ||
          row['sample'] == true ||
          time == null ||
          (earlier != null && !time.isAfter(earlier))) {
        return;
      }
      events[id] = {
        'id': id,
        'actor': actor,
        'kind': kind,
        'scenario': scenario,
        'created_at': row['created_at'],
      };
    }

    for (final answer in choices) {
      if (host) add(answer, 'placeAnswer', after: prompt);
      final ownFirstLevel = <String, Json>{};
      for (final comment in rows(answer['comments'])) {
        final target = comment['target'];
        if (target == null) {
          if (comment['member'] == me && comment['id'] is String) {
            ownFirstLevel[comment['id'] as String] = comment;
          } else if (answer['member'] == me) {
            add(comment, 'placeComment', after: answer);
          }
        } else if (ownFirstLevel.containsKey(target)) {
          add(comment, 'placeReply', after: ownFirstLevel[target]);
        }
      }
    }
    if (host || owner == null || updates is! Json) continue;
    final update = updates[scenario];
    if (update is Json &&
        update['scenario'] == scenario &&
        update['member'] == owner &&
        mine?['quietResult93'] != true &&
        when(mine) != null) {
      // A late join or rejoin must not manufacture an unread past event.
      add(update, 'placeReturn', after: mine);
    }
  }
  return events;
}

class _LocalFeedView {
  _LocalFeedView(this.world, this.me);

  final LocalWorld world;
  final String me;
  final _activity = <Json>[];
  late final _visible = _visiblePosts();

  Map<String, Json> _visiblePosts() {
    final rows = <String, Json>{};
    final voices = <(String, String, String?)>{};
    final heard = <(String, String, String, Heard)>{};
    for (final entry in world.posts.entries) {
      final row = entry.value;
      final author = row['author_id'], created = row['created_at'];
      final parent = row['parent_id'], reply = row['reply_to'];
      // Any earlier turn may anchor a later exchange. Never resolve a
      // damaged record by its map key and then display a different ID.
      if (author is! String ||
          !world.members.containsKey(author) ||
          row['id'] != entry.key ||
          row['body'] is! String ||
          row['kind'] is! String ||
          row['topic'] is! String ||
          (parent != null && parent is! String) ||
          (reply != null && reply is! String) ||
          created is! String ||
          DateTime.tryParse(created) == null) {
        continue;
      }
      if (row['intent'] == VoiceLine.wire) {
        // A restored duplicate must never reappear as a second perspective,
        // even if the viewer has hidden the speaker's original response.
        if (parent is! String ||
            VoiceLine.parse(row) == null ||
            !voices.add((author, parent, reply as String?))) {
          continue;
        }
      }
      final mode = Heard.parse(row['intent']);
      if (mode != null) {
        if (parent is! String ||
            reply is! String ||
            !topicIds.contains(row['topic']) ||
            Heard.read(row) == null ||
            !heard.add((author, parent, reply, mode))) {
          continue;
        }
      }
      if (world.visible(me, entry.key)) rows[entry.key] = row;
    }
    return rows;
  }

  static int _timeCompare(Json a, Json b) {
    final x = a['created_at'] as String, y = b['created_at'] as String;
    if (x.length == y.length) {
      return x.compareTo(y);
    }
    return DateTime.parse(x).compareTo(DateTime.parse(y));
  }

  static int _newestFirst(Json a, Json b) {
    final order = _timeCompare(b, a);
    return order != 0
        ? order
        : (a['id'] as String).compareTo(b['id'] as String);
  }

  // Keep device-only keys, profile controls and account state off the wire.
  static Json _member(Json row) => {
    'id': row['id'],
    'name': row['name'],
    'avatar': row['avatar'],
    if (row['alias_avatar'] is int) 'alias_avatar': row['alias_avatar'],
    'points': 0,
    'created_at': row['created_at'],
  };

  /// Look up exactly the post or reply addressed, never an adjacent answer.
  Json? _target(Json row) {
    final parent = row['parent_id'];
    if (parent == null) {
      return null;
    }
    final direct = row['reply_to'] == null;
    final candidate = _visible[row['reply_to'] ?? parent];
    if (candidate == null ||
        candidate['topic'] != row['topic'] ||
        _timeCompare(candidate, row) >= 0 ||
        (direct
            ? candidate['parent_id'] != null
            : candidate['kind'] != 'reply' ||
                  candidate['parent_id'] != parent)) {
      return null;
    }
    return candidate;
  }

  /// A third reader may see both speakers separately after they block each
  /// other. A linked exchange must still be readable to both participants.
  bool _sharedChain(Json row, String a, String b) {
    var turn = row;
    while (true) {
      final id = turn['id'] as String;
      if (!world.visible(a, id) || !world.visible(b, id)) {
        return false;
      }
      if (turn['parent_id'] == null) {
        return true;
      }
      if (Ground.parse(turn['intent']) != null && !_groundVisible(turn)) {
        return false;
      }
      if (CheckIn.parse(turn['intent']) != null && !_careVisible(turn)) {
        return false;
      }
      final earlier = _target(turn);
      if (earlier == null) {
        return false;
      }
      // _target requires a strictly earlier timestamp, even in corrupt data.
      turn = earlier;
    }
  }

  // A follow-up belongs only to the author of the words addressed by the
  // split. Neither a nearby reply nor a missing source may substitute for it.
  bool _groundVisible(Json row) {
    final following = row['intent'] == Ground.follow.wire;
    final split = following ? _target(row) : row;
    if (split == null || split['intent'] != Ground.split.wire) {
      return false;
    }
    final source = _target(split);
    final root = _visible[row['parent_id']];
    return root != null &&
        source != null &&
        _groundSource(source) &&
        split['author_id'] != source['author_id'] &&
        (!following || row['author_id'] == source['author_id']) &&
        world._intactChain(row, root);
  }

  bool _careVisible(Json row) {
    final updating = row['intent'] == CheckIn.update.wire;
    final question = updating ? _target(row) : row;
    if (question == null || question['intent'] != CheckIn.ask.wire) {
      return false;
    }
    final source = _target(question);
    final root = _visible[row['parent_id']];
    return root != null &&
        source != null &&
        _checkInSource(source) &&
        question['author_id'] != source['author_id'] &&
        (!updating || row['author_id'] == source['author_id']) &&
        world._intactChain(row, root);
  }

  bool _echoVisible(Json row, Understanding intent) {
    final question = intent.isAnswer ? _target(row) : row;
    if (question == null || question['intent'] != Understanding.check.wire) {
      return false;
    }
    final original = _target(question);
    if (original == null ||
        Understanding.parse(original['intent']) != null ||
        original['author_id'] == question['author_id'] ||
        (intent.isAnswer && row['author_id'] != original['author_id'])) {
      return false;
    }
    return _sharedChain(
      row,
      question['author_id'] as String,
      original['author_id'] as String,
    );
  }

  bool _effectVisible(Json row, Json? target) {
    if (target == null ||
        target['author_id'] == row['author_id'] ||
        PublicEffect.parse(target['intent']) != null) {
      return false;
    }
    final echo = Understanding.parse(target['intent']);
    if (echo != null && !_echoVisible(target, echo)) {
      return false;
    }
    return _sharedChain(
      row,
      row['author_id'] as String,
      target['author_id'] as String,
    );
  }

  /// Resolve A -> B -> A -> B by following the exact addressed replies.
  /// This runs for both a draft and a restored turn. The common ancestry
  /// walker separately checks visibility, ordering and linked quotations.
  bool _heardVisible(Json row, Json? target, Heard mode) {
    final root = _visible[row['parent_id']];
    if (root == null ||
        root['intent'] == 'listen' ||
        target == null ||
        target['kind'] != 'reply' ||
        target['id'] != row['reply_to'] ||
        target['parent_id'] != row['parent_id'] ||
        target['author_id'] == row['author_id']) {
      return false;
    }
    final again = mode == Heard.again;
    if (again && target['intent'] != Heard.note.wire) return false;
    final reply = again ? _target(target) : target;
    if (reply == null ||
        reply['kind'] != 'reply' ||
        Heard.parse(reply['intent']) != null ||
        reply['intent'] == 'listen') {
      return false;
    }
    final original = _target(reply);
    final note = again ? target : row;
    if (original == null ||
        original['intent'] == 'listen' ||
        original['author_id'] != note['author_id'] ||
        original['author_id'] == reply['author_id'] ||
        (again && row['author_id'] != reply['author_id'])) {
      return false;
    }
    final body = row['body'] as String;
    return !Heard.copiesSource(body, target['body'] as String) &&
        (!again || !Heard.copiesSource(body, reply['body'] as String));
  }

  /// Picks, sentence replies and other linked responses require every turn.
  /// Walk iteratively, including any links to another discussion.
  bool _contextVisible(String id, String author, {bool opinion = false}) {
    final source = _visible[id];
    if (source == null || source['author_id'] != author) return false;
    final speakers = <String>{};
    final visited = <String>{};
    var turn = source;
    while (true) {
      if ((opinion && turn['intent'] == 'listen') ||
          !visited.add(turn['id'] as String) ||
          turn['reply_target_unavailable'] == true ||
          turn['quote_unavailable'] == true ||
          turn['quote_hidden'] == true) {
        return false;
      }
      speakers.add(turn['author_id'] as String);
      if (turn['parent_id'] != null) {
        final previous = _target(turn);
        if (turn['kind'] != 'reply' ||
            previous == null ||
            _invalidTurn(turn, previous)) {
          return false;
        }
        turn = previous;
      } else {
        if (_needsContext(turn) ||
            !const {'story', 'ask'}.contains(turn['kind'])) {
          return false;
        }
        if (turn['quote_id'] == null) break;
        final quote = _quoteTarget(turn);
        if (quote == null) return false;
        turn = quote;
      }
    }
    // A bystander may still see both participants separately after a block.
    // Don't connect them through a story that one of them can no longer see.
    for (final speaker in speakers) {
      if (visited.any((post) => !world.visible(speaker, post))) return false;
    }
    return true;
  }

  bool _detached(Json row, Json? target) => _needsContext(row)
      ? !_contextVisible(row['id'] as String, row['author_id'] as String)
      : _invalidTurn(row, target);

  bool _invalidTurn(Json row, Json? target) {
    final echo = Understanding.parse(row['intent']);
    final heard = Heard.parse(row['intent']);
    return (heard != null && !_heardVisible(row, target, heard)) ||
        (row['intent'] == VoiceLine.wire &&
            !_voiceSource(row, target, _visible[row['parent_id']])) ||
        (row['passage'] != null && !_validPassage(row, target)) ||
        (Ground.parse(row['intent']) != null && !_groundVisible(row)) ||
        (CheckIn.parse(row['intent']) != null && !_careVisible(row)) ||
        (echo != null && !_echoVisible(row, echo)) ||
        (PublicEffect.parse(row['intent']) != null &&
            !_effectVisible(row, target));
  }

  Json? _source(Json row) {
    final source = _quoteTarget(row);
    if (source != null &&
        _needsContext(source) &&
        !_contextVisible(
          source['id'] as String,
          source['author_id'] as String,
        )) {
      return null;
    }
    return source;
  }

  Json? _quoteTarget(Json row) {
    if (row['quote_id'] == null ||
        row['quote_hidden'] == true ||
        row['kind'] != 'story' ||
        row['parent_id'] != null) {
      return null;
    }
    final source = _visible[row['quote_id']];
    if (source == null ||
        source['quote_id'] != null ||
        _timeCompare(source, row) >= 0 ||
        _invalidTurn(source, _target(source))) {
      return null;
    }
    final writer = row['author_id'] as String,
        speaker = source['author_id'] as String;
    if (!world.visible(speaker, row['id'] as String) ||
        !_sharedChain(source, writer, speaker)) {
      return null;
    }
    if (PracticeKind.parse(row['intent']) != null) {
      final target = _target(source);
      if (FirstMove.parse(source['intent']) == null ||
          target == null ||
          target['author_id'] == speaker ||
          FirstMove.parse(target['intent']) != null ||
          (target['parent_id'] == null && target['intent'] == 'listen')) {
        return null;
      }
    } else if (writer == speaker) {
      return null;
    }
    return source;
  }

  void _notify(
    Json row,
    String kind,
    String actor,
    String? post, {
    String? effect,
    bool? thanked,
    String? time,
  }) {
    if (actor == me ||
        !world.members.containsKey(actor) ||
        world.blocked(me, actor)) {
      return;
    }
    _activity.add({
      'id': row['id'],
      'kind': kind,
      'actor': actor,
      'post': post,
      'created_at': time ?? row['created_at'],
      if (effect != null) 'effect': effect,
      if (thanked != null) 'thanked': thanked,
    });
  }

  List<Json> _posts(Map<String, Json> subscribed) {
    final result = <Json>[];
    final peers = <String>{};
    for (final row in _visible.values) {
      final parent = row['parent_id'] as String?;
      final author = row['author_id'] as String;
      final root = _visible[parent];
      final target = _target(row);
      final detached = _detached(row, target);
      final missing = detached || (row['reply_to'] != null && target == null);
      final source = _source(row);

      if (source != null && source['author_id'] == me) {
        _notify(row, 'quote', author, row['id'] as String);
      }
      if (parent != null && root != null && !detached) {
        if (row['reply_to'] == null && author != root['author_id']) {
          peers.add(parent);
        }
        final watch = subscribed[parent];
        final addressed = !missing && target?['author_id'] == me;
        if (addressed || (watch != null && _timeCompare(row, watch) > 0)) {
          final update =
              Outcome.parse(row['intent']) != null &&
              author == root['author_id'];
          _notify(
            row,
            update
                ? 'update'
                : addressed
                ? 'reply'
                : 'watch',
            author,
            row['id'] as String,
          );
        }
      }
      // Orphans retain only their own words, without a link or target ID.
      result.add({
        'id': row['id'],
        'author_id': author,
        'topic': row['topic'],
        'kind': row['kind'],
        'body': row['body'],
        'intent':
            missing &&
                (row['intent'] == VoiceLine.wire ||
                    Heard.parse(row['intent']) != null)
            ? null
            : row['intent'],
        'created_at': row['created_at'],
        'parent_id': parent,
        if (!missing && parent != null && row['passage'] is int)
          'passage': row['passage'],
        if (source != null)
          'quote_id': source['id']
        else if (row['quote_id'] != null)
          'quote_unavailable': true,
        if (missing)
          'reply_target_unavailable': true
        else
          'reply_to': row['reply_to'],
        'helpful': 0,
        'voted': false,
      });
    }
    for (final row in result) {
      if (row['parent_id'] == null) {
        row['has_peer_reply'] = peers.contains(row['id']);
      }
    }
    return result..sort(_newestFirst);
  }

  void _reactions(Map<String, String> mine, Set<String> received) {
    final incoming = <Json>[];
    for (final reaction in world.impacts) {
      final actor = reaction['actor'] as String;
      final id = reaction['post'] as String;
      final row = _visible[id];
      if (row == null || !world.members.containsKey(actor)) {
        continue;
      }
      final author = row['author_id'] as String;
      if (author == actor || (actor != me && author != me)) {
        continue;
      }
      final kind = reaction['kind'] as String;
      if (actor == me) {
        final type = row['parent_id'] == null ? 'post' : 'reply';
        mine['$type:$id'] = kind;
      }
      if (!world.visible(actor, id) || !world.visible(author, id)) {
        continue;
      }
      if (author == me) {
        incoming.add(reaction);
      } else if (reaction['thanked_at'] case final String time) {
        _notify(reaction, 'thanks', author, id, effect: kind, time: time);
      }
    }
    incoming.sort(_newestFirst);
    for (final reaction in incoming.take(80)) {
      final effect = reaction['kind'] as String;
      received.add(effect);
      _notify(
        reaction,
        'impact',
        reaction['actor'] as String,
        reaction['post'] as String,
        effect: effect,
        thanked: reaction['thanked_at'] != null,
      );
    }
  }

  Json snapshot(Json owner) {
    final people = <Json>[], following = <String>[], mutual = <String>[];
    for (final person in world.members.entries) {
      final id = person.key;
      if (id == me || world.blocked(me, id)) {
        continue;
      }
      people.add(_member(person.value));
      if (world.followsMember(me, id)) {
        following.add(id);
      }
      if (world.mutual(me, id)) {
        mutual.add(id);
      }
    }
    for (final edge in world.follows) {
      if (edge['member'] == me) {
        _notify(edge, 'follow', edge['actor'] as String, null);
      }
    }
    final watching = <String, Json>{
      for (final row in world.watches)
        if (row['actor'] == me &&
            _visible.containsKey(row['post']) &&
            _visible[row['post']]!['parent_id'] == null)
          row['post'] as String: row,
    };
    final posts = _posts(watching);
    final branches = _branchActivity71(posts);
    final asked = world._askedSources();
    final mine = <String, String>{};
    final received = <String>{};
    _reactions(mine, received);
    final invites = _visibleOpinions();
    final places = world.placeView69();
    places['returns'] = world.placeReturns70(places);
    _activity.addAll(placeEvents70(places, me).values);
    _activity.sort(_newestFirst);
    return {
      'signedIn': true,
      'me': _member(owner),
      'members': people,
      'blocked': [
        for (final row in world.blocks)
          if (row['actor'] == me)
            if (world.members[row['member']] case final member?)
              _member(member),
      ],
      'post_intents': true,
      'posts': posts,
      'picks': _visiblePicks(),
      'pickSources': [
        for (final row in posts)
          if (row['author_id'] == me &&
              _contextVisible(row['id'] as String, me))
            row['id'],
      ],
      'opinionInvites': invites,
      'ties67': world.tiesView67(),
      'safety67': world.safetyView67(),
      'daily67': world.dailyView67(),
      'place69': places,
      'post69': world.postView69(),
      'following': following,
      'mutual': mutual,
      'saved': [
        for (final row in world.saves)
          if (row['actor'] == me && _visible.containsKey(row['post']))
            row['post'],
      ],
      'later': [
        for (final row in world.later.reversed)
          if (row['actor'] == me)
            if (_visible[row['post']] case final source?)
              if (world._canPlanCheckIn(source, asked)) row['post'],
      ],
      'watched': watching.keys.toList(),
      if (branches.isNotEmpty) 'watch71': branches,
      'activity': _activity.take(80).toList(),
      'hasUnreadDirect': mutual.isNotEmpty && world.hasUnread(me),
      'seenAt': world.seen[me],
      'my_impacts': mine,
      'impact_summary': received.toList(),
    };
  }
}
