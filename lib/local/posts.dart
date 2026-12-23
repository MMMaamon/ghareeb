part of 'world.dart';

String _postText(Object? raw) {
  if (raw is! String ||
      raw.runes.any(
        (c) =>
            (c < 32 && c != 9 && c != 10 && c != 13) ||
            c == 127 ||
            (c >= 0xd800 && c <= 0xdfff),
      )) {
    throw const CommunityError('gh_invalid');
  }
  final body = screenDemoText(raw);
  if (RegExp(r'ftp\s*:', caseSensitive: false).hasMatch(body)) {
    throw const CommunityError('gh_contact');
  }
  return body;
}

/// Screen the whole text for e.g. contact details split across paragraphs,
/// then also check each passage. Store only the two independent passages.
String _twoPassages(String body, {required int maximum}) {
  final parts = body.split('\n\n');
  if (parts.length != 2 ||
      parts.any((p) => p.contains(RegExp(r'[\r\n\u2028\u2029]')))) {
    throw const CommunityError('gh_invalid');
  }
  final first = _postText(parts.first), second = _postText(parts.last);
  if (first == second ||
      [
        first,
        second,
      ].any((s) => s.runes.length < 6 || s.runes.length > maximum)) {
    throw const CommunityError('gh_invalid');
  }
  return '$first\n\n$second';
}

bool _passageIntent(Object? intent) =>
    intent == null ||
    ReplyStyle.parse(intent) != null ||
    PublicEffect.parse(intent) != null;

/// Only the index is stored. Resolve it on the exact addressed turn, never
/// on a substitute parent or on words supplied by the person replying.
bool _validPassage(Json row, Json? target) {
  final index = row['passage'];
  final response = row['body'];
  final source = target?['body'];
  final intent = row['intent'];
  if (target == null ||
      row['kind'] != 'reply' ||
      row['parent_id'] == null ||
      row['author_id'] == target['author_id'] ||
      row['quote_id'] != null ||
      index is! int ||
      index < 0 ||
      source is! String ||
      response is! String ||
      response.runes.length < 6 ||
      response.runes.length > 600 ||
      response == source ||
      !_passageIntent(intent) ||
      (target['intent'] == 'listen' &&
          intent != null &&
          intent != ReplyStyle.support.name)) {
    return false;
  }
  final parts = splitPassages(source);
  return index < parts.length && response != parts[index];
}

Json _postDraft(String actor, Json request) {
  final id = _actionId(request['id']),
      topic = request['topic'],
      kind = request['kind'];
  String? ref(String name) =>
      request[name] == null ? null : _actionId(request[name]);
  final parent = ref('parent'), reply = ref('replyTo'), quote = ref('quoteId');
  final intent = request['intent'];
  final isReply = kind == 'reply';
  final practice = PracticeKind.parse(intent) != null;
  if (!topicIds.contains(topic) ||
      !const {'story', 'ask', 'reply'}.contains(kind) ||
      (isReply ? parent == null : parent != null || reply != null) ||
      (quote != null &&
          (kind != 'story' || quote == id || intent == 'invite')) ||
      (practice && quote == null)) {
    throw const CommunityError('gh_invalid');
  }
  final echo = Understanding.parse(intent) != null;
  final care = CheckIn.parse(intent) != null;
  final ground = Ground.parse(intent);
  final effect = PublicEffect.parse(intent) != null;
  final move = FirstMove.parse(intent) != null;
  final voice = intent == VoiceLine.wire;
  final heard = Heard.parse(intent);
  if (heard != null && (!isReply || reply == null)) {
    throw const CommunityError('gh_invalid');
  }
  final valid = isReply
      ? heard != null ||
            voice ||
            ground != null ||
            care ||
            echo ||
            effect ||
            move ||
            Outcome.parse(intent) != null ||
            ReplyStyle.parse(intent) != null
      : practice || intent == 'invite' || PostIntent.parse(intent) != null;
  if (intent != null && !valid) {
    throw const CommunityError('gh_invalid');
  }
  final raw = request['body'];
  if (raw is! String) throw const CommunityError('gh_invalid');
  final body = heard != null
      ? Heard.validate(raw)
      : voice
      ? VoiceLine.validate(raw)
      : _postText(raw);
  final n = body.runes.length;
  final passage = request['passage'];
  if (passage != null &&
      (!isReply || passage is! int || passage < 0 || !_passageIntent(intent))) {
    throw const CommunityError('gh_invalid');
  }
  final shortReply =
      passage != null || echo || effect || care || ground == Ground.follow;
  if (((move || shortReply) && n < 6) || (shortReply && n > 600)) {
    throw const CommunityError('gh_invalid');
  }
  return {
    'id': id,
    'author_id': actor,
    'kind': kind,
    'topic': topic,
    'body': practice
        ? _twoPassages(body, maximum: 599)
        : ground == Ground.split
        ? _twoPassages(body, maximum: 299)
        : body,
    'intent': intent,
    'parent_id': parent,
    'reply_to': reply,
    'quote_id': quote,
    if (passage != null) 'passage': passage,
  };
}

bool _needsContext(Json row) =>
    row['passage'] != null ||
    row['intent'] == VoiceLine.wire ||
    Heard.parse(row['intent']) != null;

bool _voiceSource(Json row, Json? target, Json? root) =>
    target != null &&
    root != null &&
    row['author_id'] != target['author_id'] &&
    root['intent'] != 'listen' &&
    target['intent'] != 'listen' &&
    target['intent'] != VoiceLine.wire &&
    !VoiceLine.copiesSource(row['body'] as String, target['body'] as String);

bool _groundSource(Json row) =>
    Ground.parse(row['intent']) == null &&
    (row['parent_id'] != null || row['intent'] != 'listen');

bool _checkInSource(Json row) =>
    CheckIn.parse(row['intent']) == null &&
    (row['parent_id'] != null || row['intent'] != 'listen');

/// Writes use the current persona and current discussion. Request fields
/// cannot select another author, supply a timestamp or copy in an excerpt.
extension LocalPosts on LocalWorld {
  void postAction(Json input) {
    if (!members.containsKey(viewer) ||
        (input.containsKey('viewer') && input['viewer'] != viewer)) {
      throw const CommunityError('gh_session');
    }
    switch (input['op']) {
      case 'publish':
        _publishPost(_postDraft(viewer, input));
      case 'withdraw':
        _withdrawPost(_actionId(input['post']));
      case 'unlink':
        final linked = posts[_actionId(input['post'])];
        if (linked == null ||
            linked['kind'] != 'story' ||
            linked['parent_id'] != null ||
            posts[linked['quote_id']]?['author_id'] != viewer) {
          throw const CommunityError('gh_missing');
        }
        linked['quote_hidden'] = true;
      default:
        throw const CommunityError('gh_invalid');
    }
  }

  void _withdrawPost(String id) {
    final old = posts[id];
    if (old == null && retiredPosts[id]?['author_id'] == viewer) {
      return;
    }
    if (old == null || old['author_id'] != viewer) {
      throw const CommunityError('gh_missing');
    }
    // Retrying a lost publish acknowledgement may never bring deleted words
    // back or attach existing replies to different words using the same ID.
    retiredPosts[id] = {
      'author_id': viewer,
      'created_at': old['created_at'],
      'is_reply': old['parent_id'] != null,
    };
    posts.remove(id);
    for (final rows in [impacts, saves, later, watches, reports, picks]) {
      rows.removeWhere((entry) => entry['post'] == id);
    }
  }

  void _publishPost(Json draft) {
    final id = draft['id'] as String;
    final old = posts[id];
    if (old != null) {
      if (old['passage'] == draft['passage'] &&
          draft.entries.every((field) => old[field.key] == field.value)) {
        if (_needsContext(draft) &&
            !_LocalFeedView(this, viewer)._contextVisible(id, viewer)) {
          throw const CommunityError('gh_missing');
        }
        return;
      }
      throw const CommunityError('gh_invalid');
    }
    if (retiredPosts.containsKey(id)) {
      throw const CommunityError('gh_invalid');
    }
    final parent = draft['parent_id'] as String?;
    final quote = draft['quote_id'] as String?;
    if (parent != null) _validatePostReply(draft, parent);
    if (quote != null) _validatePostQuote(draft, quote);

    // Validate duplicates and referenced turns first. Only an accepted draft
    // can count as another attempt to repeat the same reply.
    guardSafety67('publish', {
      ...draft,
      'parent': parent,
      'replyTo': draft['reply_to'],
    });

    final created = now();
    final cutoff = DateTime.parse(created).subtract(const Duration(days: 1));
    final reply = parent != null;
    bool recent(Json p) {
      final stamp = p['created_at'];
      return p['author_id'] == viewer &&
          (stamp is! String ||
              (DateTime.tryParse(stamp)?.isAfter(cutoff) ?? true));
    }

    final active = posts.values
        .where((p) => (p['parent_id'] != null) == reply && recent(p))
        .length;
    final deleted = retiredPosts.values
        .where((p) => p['is_reply'] == reply && recent(p))
        .length;
    if (active + deleted >= (reply ? 180 : 45)) {
      throw const CommunityError('gh_limit');
    }
    posts[id] = {...draft, 'created_at': created, 'voted': false, 'helpful': 0};
    // A failed write must leave the reminder intact. Neither a regular reply
    // nor a question from someone else fulfils this person's intention.
    if (draft['intent'] == CheckIn.ask.wire) {
      _markLater((draft['reply_to'] ?? parent) as String, false);
    }
  }

  Json _postForViewer(String id) {
    final row = posts[id];
    if (row == null || !visible(viewer, id)) {
      throw const CommunityError('gh_missing');
    }
    return row;
  }

  /// Follow the addressed branch all the way back to its own root. A
  /// third observer cannot rejoin a conversation after either speaker
  /// blocks the other or reports a turn in their linked exchange.
  bool _intactChain(Json start, Json root) {
    if (root['parent_id'] != null ||
        !const {'story', 'ask'}.contains(root['kind'])) {
      return false;
    }
    final readers = {viewer, start['author_id'] as String};
    final visited = <String>{};
    var turn = start;
    while (true) {
      final id = turn['id'] as String;
      if (!visited.add(id) ||
          turn['topic'] != root['topic'] ||
          turn['reply_target_unavailable'] == true) {
        return false;
      }
      if (id == root['id']) {
        break;
      }
      if (turn['parent_id'] != root['id'] || turn['kind'] != 'reply') {
        return false;
      }
      final previous = posts[turn['reply_to'] ?? root['id']];
      if (previous == null ||
          !DateTime.parse(
            turn['created_at'] as String,
          ).isAfter(DateTime.parse(previous['created_at'] as String))) {
        return false;
      }
      if (_needsContext(turn) ||
          Understanding.parse(turn['intent']) != null ||
          CheckIn.parse(turn['intent']) != null ||
          Ground.parse(turn['intent']) != null ||
          PublicEffect.parse(turn['intent']) != null) {
        readers.add(turn['author_id'] as String);
        readers.add(previous['author_id'] as String);
      }
      turn = previous;
    }
    for (final reader in readers) {
      if (visited.any((id) => !visible(reader, id))) {
        return false;
      }
    }
    return true;
  }

  void _requirePostChain(Json start, Json root) {
    if (!_intactChain(start, root)) throw const CommunityError('gh_missing');
  }

  Set<String> _askedSources() => {
    for (final row in posts.values)
      if (row['author_id'] == viewer && row['intent'] == CheckIn.ask.wire)
        (row['reply_to'] ?? row['parent_id']) as String,
  };

  bool _canPlanCheckIn(Json source, Set<String> asked) {
    if (source['author_id'] == viewer ||
        !_checkInSource(source) ||
        asked.contains(source['id'])) {
      return false;
    }
    final root = posts[source['parent_id'] ?? source['id']];
    return root != null && _intactChain(source, root);
  }

  void _validatePostQuote(Json draft, String id) {
    final source = _postForViewer(id);
    final root = _postForViewer((source['parent_id'] ?? id) as String);
    if (source['quote_id'] != null ||
        root['parent_id'] != null ||
        (_needsContext(source) &&
            !_LocalFeedView(
              this,
              viewer,
            )._contextVisible(id, source['author_id'] as String))) {
      throw const CommunityError('gh_missing');
    }
    _requirePostChain(source, root);
    if (PracticeKind.parse(draft['intent']) == null) {
      if (source['author_id'] == viewer || draft['body'] == source['body']) {
        throw const CommunityError('gh_missing');
      }
      return;
    }
    final target = _postForViewer((source['reply_to'] ?? root['id']) as String);
    if (FirstMove.parse(source['intent']) == null ||
        source['kind'] != 'reply' ||
        target['author_id'] == source['author_id'] ||
        target['intent'] == 'listen' ||
        FirstMove.parse(target['intent']) != null ||
        (draft['body'] as String).split('\n\n').contains(source['body'])) {
      throw const CommunityError('gh_missing');
    }
  }

  void _validatePostReply(Json draft, String parent) {
    final root = _postForViewer(parent);
    final ref = draft['reply_to'] as String?;
    final target = ref == null ? root : _postForViewer(ref);
    if (root['parent_id'] != null ||
        root['topic'] != draft['topic'] ||
        target['topic'] != root['topic'] ||
        (ref != null &&
            (target['parent_id'] != parent || target['kind'] != 'reply'))) {
      throw const CommunityError('gh_missing');
    }
    final intent = draft['intent'];
    if (_needsContext(draft)) {
      final view = _LocalFeedView(this, viewer);
      if (target['author_id'] == viewer ||
          !view._contextVisible(
            target['id'] as String,
            target['author_id'] as String,
          )) {
        throw const CommunityError('gh_missing');
      }
      final heard = Heard.parse(intent);
      if (intent == VoiceLine.wire || heard != null) {
        final eligible = heard != null
            ? view._heardVisible(draft, target, heard)
            : _voiceSource(draft, target, root);
        if (!eligible) {
          throw const CommunityError('gh_missing');
        }
        if (posts.values.any(
          (p) =>
              p['author_id'] == viewer &&
              p['parent_id'] == parent &&
              p['reply_to'] == ref &&
              p['intent'] == intent,
        )) {
          throw const CommunityError('gh_duplicate');
        }
        return;
      }
      if (!_validPassage(draft, target)) {
        throw const CommunityError('gh_invalid');
      }
    }
    if (Outcome.parse(intent) != null &&
        (root['author_id'] != viewer ||
            (ref != null && target['author_id'] == viewer))) {
      throw const CommunityError('gh_missing');
    }
    final echo = Understanding.parse(intent);
    final care = CheckIn.parse(intent);
    final ground = Ground.parse(intent);
    final effect = PublicEffect.parse(intent);
    final move = FirstMove.parse(intent);
    if (echo == null &&
        effect == null &&
        move == null &&
        care == null &&
        ground == null) {
      return;
    }
    _requirePostChain(target, root);
    if (target['author_id'] == viewer || target['body'] == draft['body']) {
      throw const CommunityError('gh_missing');
    }
    final previous = posts.values.where(
      (p) =>
          p['author_id'] == viewer &&
          p['parent_id'] == parent &&
          p['reply_to'] == ref,
    );
    if (ground != null) {
      if (ground == Ground.split) {
        if (!_groundSource(target) ||
            (draft['body'] as String).split('\n\n').contains(target['body'])) {
          throw const CommunityError('gh_missing');
        }
      } else {
        // Resolve the author from the exact split, not its root post.
        if (ref == null || target['intent'] != Ground.split.wire) {
          throw const CommunityError('gh_missing');
        }
        final source = _postForViewer((target['reply_to'] ?? parent) as String);
        if (!_groundSource(source) ||
            source['author_id'] != viewer ||
            source['body'] == draft['body'] ||
            (target['body'] as String).split('\n\n').contains(draft['body'])) {
          throw const CommunityError('gh_missing');
        }
      }
      if (previous.any((p) => p['intent'] == ground.wire)) {
        throw const CommunityError('gh_duplicate');
      }
      return;
    }
    if (care != null) {
      if (care == CheckIn.ask) {
        if (!_checkInSource(target)) {
          throw const CommunityError('gh_missing');
        }
      } else {
        if (ref == null || target['intent'] != CheckIn.ask.wire) {
          throw const CommunityError('gh_missing');
        }
        final source = _postForViewer((target['reply_to'] ?? parent) as String);
        if (!_checkInSource(source) ||
            source['author_id'] != viewer ||
            source['body'] == draft['body']) {
          throw const CommunityError('gh_missing');
        }
      }
      if (previous.any((p) => p['intent'] == care.wire)) {
        throw const CommunityError('gh_duplicate');
      }
      return;
    }
    if (move != null) {
      if (target['intent'] == 'listen' ||
          FirstMove.parse(target['intent']) != null) {
        throw const CommunityError('gh_missing');
      }
      // Only the most recent surviving choice counts for this addressee.
      final last = previous
          .where((p) => FirstMove.parse(p['intent']) != null)
          .lastOrNull;
      if (last?['intent'] == intent) {
        throw const CommunityError('gh_same_move');
      }
      return;
    }
    if (effect != null) {
      if (PublicEffect.parse(target['intent']) != null) {
        throw const CommunityError('gh_missing');
      }
      if (previous.any((p) => PublicEffect.parse(p['intent']) != null)) {
        throw const CommunityError('gh_duplicate');
      }
      return;
    }
    final mode = Understanding.parse(target['intent']);
    final answering = echo != Understanding.check;
    if (!answering) {
      if (mode != null) {
        throw const CommunityError('gh_missing');
      }
    } else {
      if (mode != Understanding.check) {
        throw const CommunityError('gh_missing');
      }
      final original = _postForViewer((target['reply_to'] ?? parent) as String);
      if (original['author_id'] != viewer ||
          original['body'] == draft['body'] ||
          Understanding.parse(original['intent']) != null) {
        throw const CommunityError('gh_missing');
      }
    }
    if (previous.any(
      (p) => Understanding.parse(p['intent'])?.isAnswer == answering,
    )) {
      throw const CommunityError('gh_duplicate');
    }
  }
}
