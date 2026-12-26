part of 'world.dart';

/// A decision is independent of its poll. Every option, including a different
/// course of action, still needs the person's own words and their reason.
const starterRounds69 = {
  'friend': (
    title: 'صاحبك',
    prompt:
        'صاحبي اتكلم عليّا في غيابي. النهارده طلب مني أوصّله لمقابلة شغل مهمة. لو كنت مكاني، هتعمل إيه؟',
    choices: ['أوصّله الأول', 'أصارحه الأول', 'أعتذر له', 'تصرف تاني'],
  ),
  'work': (
    title: 'الشغل',
    prompt:
        'في الاجتماع المدير شكرني لوحدي على فكرة زميلي. زميلي سكت والاجتماع لسه شغّال. أعمل إيه؟',
    choices: ['أتكلم دلوقتي', 'أسأله الأول', 'أستنى للآخر', 'تصرف تاني'],
  ),
  'trust': (
    title: 'الخصوصية',
    prompt:
        'حد في الشلّة بعتلي صورة محرجة لصاحبنا. لقيتها نزلت في الجروب والكل بيضحك. أردّ إزاي؟',
    choices: ['أردّ في الجروب', 'أكلّمه لوحده', 'أطمن على صاحبي', 'تصرف تاني'],
  ),
  'street': (
    title: 'في الطريق',
    prompt:
        'واقف في طابور طويل، وحد مستعجل طلب يعدّي قدّامي عشان يلحق القطر. في ناس كتير ورايا. أتصرف إزاي؟',
    choices: ['أبدّل مكاننا', 'أسأل اللي ورايا', 'أعتذر له', 'تصرف تاني'],
  ),
};

const placeRounds69 = {...starterRounds69, ...officialRounds75};

/// The two fields are also checked together so a contact split across them
/// is treated in exactly the same way as in a public post.
(String, String) placeWords69(Object? what, Object? why) {
  final first = _postText(what), second = _postText(why);
  if (first.contains(RegExp(r'[\r\n\u2028\u2029]')) ||
      second.contains(RegExp(r'[\r\n\u2028\u2029]'))) {
    throw const CommunityError('gh_invalid');
  }
  _twoPassages(_postText('$first\n\n$second'), maximum: 240);
  return (first, second);
}

String placeComment69(Object? raw) {
  final text = _postText(raw);
  if (text.runes.length < 6 || text.runes.length > 240) {
    throw const CommunityError('gh_invalid');
  }
  return text;
}

/// Only the first two choices are authored. The extra option is localized by
/// the client and is never taken from an untrusted request or saved draft.
({String prompt, List<String> choices}) placeQuestion70(
  Object? rawPrompt,
  Object? rawChoices,
) {
  if (rawChoices is! List || rawChoices.length != 2) {
    throw const CommunityError('gh_invalid');
  }
  final prompt = _postText(rawPrompt);
  final choices = rawChoices.map(_postText).toList();
  String normalized(String value) => value.toLowerCase().replaceAll(
    RegExp(r'[\s\u0640\u064b-\u065f\p{P}]', unicode: true),
    '',
  );
  final distinct = {for (final choice in choices) normalized(choice)};
  if (prompt.runes.length < 12 ||
      prompt.runes.length > 360 ||
      choices.any(
        (text) =>
            text.runes.length < 2 ||
            text.runes.length > 52 ||
            text.contains(RegExp(r'[\r\n\u2028\u2029]')),
      ) ||
      distinct.length != 2 ||
      distinct.contains(normalized('تصرف تاني')) ||
      distinct.contains(normalized('Something else'))) {
    throw const CommunityError('gh_invalid');
  }
  // Check the three fields jointly for contact details split across fields.
  _postText([prompt, ...choices].join(' '));
  return (prompt: prompt, choices: choices);
}

/// Gated contributions intentionally live outside the general post index.
/// A feed, search, profile preview or an alert must never disclose an answer
/// or vote to someone who hasn't participated in this particular round.
extension LocalPlace69 on LocalWorld {
  void _seedPlace69() {
    if (place69['seeded'] == true || examples.length != 4) return;
    place69['seeded'] = true;
    void add(String round, int n, int vote, String action, String reason) {
      final id = uuid();
      place69[id] = <String, dynamic>{
        'id': id,
        'member': examples[n],
        'scenario': round,
        'sample': true,
        'vote': vote,
        'action': action,
        'why': reason,
      };
    }

    add(
      'friend',
      2,
      0,
      'هوصّله وفي طريق الرجوع هسأله عن اللي وصلني.',
      'نفسي أسمع منه، بس مش عايز أضيّع عليه فرصة الشغل.',
    );
    add(
      'friend',
      3,
      3,
      'هطلب له عربية وأقابله بالليل في مكان هادي.',
      'أنا زعلان دلوقتي وخايف نتخانق وهو داخل المقابلة.',
    );
    add(
      'work',
      1,
      0,
      'هقول إن الفكرة بتاعته وأسيب له يكمل الشرح.',
      'هو اللي جرّبها وعارف يرد على أسئلتهم أحسن مني.',
    );
    add(
      'work',
      3,
      1,
      'هصحّح الاسم وأبعت له أسأله لو حابب يشرح بنفسه.',
      'آخر مرة اتوتر لما طلبت منه يتكلم من غير تحضير.',
    );
    add(
      'trust',
      2,
      2,
      'هطمن عليه وأسأله يحب أعمل إيه قبل ما أردّ.',
      'ممكن تدخّلي قدام الناس يحرجه أكتر.',
    );
    add(
      'trust',
      3,
      0,
      'هطلب بهدوء إننا نمسح الصورة من غير ما أقتبسها.',
      'أنا ضحكت في الأول وعايز أصلّح ده قدام نفس الناس.',
    );
    add(
      'street',
      1,
      0,
      'هديه مكاني وأقف أنا في آخر الطابور.',
      'الوقت اللي أقدر أتنازل عنه هو وقتي أنا.',
    );
    add(
      'street',
      2,
      3,
      'هسأل الموظف لو فيه شباك للقطر اللي قرب يتحرك.',
      'يمكن نلحقه من غير ما نعطّل حد مستعجل زيه.',
    );
  }

  // Prompts, participants and reports have different visibility rules. Never
  // merge raw question properties into the feed. In particular an outcome
  // or a report stored with a prompt is not a public part of the prompt.
  Map<String, Json> _questions70() {
    final result = <String, Json>{};
    if (!members.containsKey(viewer)) return result;
    for (final entry in place69.entries) {
      if (!entry.key.startsWith('prompt:')) continue;
      final raw = entry.value;
      if (raw is! Json) continue;
      final owner = raw['member'], id = raw['id'], created = raw['created_at'];
      if (id is! String ||
          !_actionUuid.hasMatch(id) ||
          entry.key != 'prompt:$id' ||
          owner is! String ||
          !members.containsKey(owner) ||
          blocked(viewer, owner) ||
          created is! String ||
          DateTime.tryParse(created) == null ||
          place69.containsKey('retired:$id') ||
          _hidden70(viewer, id)) {
        continue;
      }
      try {
        final draft = placeQuestion70(raw['prompt'], raw['choices']);
        result[id] = {
          'id': id,
          'member': owner,
          'created_at': created,
          'prompt': draft.prompt,
          'choices': draft.choices,
        };
      } on CommunityError {
        continue;
      }
    }
    return result;
  }

  bool _hidden70(String reader, String id) =>
      place69.containsKey('flag:$reader:$id');

  void _createQuestion70(Json input) {
    guardSafety67('publish');
    final id = _actionId(input['id']);
    final draft = placeQuestion70(input['prompt'], input['choices']);
    final detail = placeDetail71(input['detail'], draft.prompt, draft.choices);
    final old = place69['prompt:$id'];
    if (old is Json &&
        old['member'] == viewer &&
        old['prompt'] == draft.prompt &&
        old['detail'] == detail &&
        jsonEncode(old['choices']) == jsonEncode(draft.choices)) {
      return;
    }
    if (old != null ||
        place69.containsKey('retired:$id') ||
        place69.containsKey(id) ||
        posts.containsKey(id) ||
        members.containsKey(id)) {
      throw const CommunityError('gh_invalid');
    }
    place69['prompt:$id'] = <String, dynamic>{
      'id': id,
      'member': viewer,
      'created_at': now(),
      'prompt': draft.prompt,
      'choices': draft.choices,
      if (detail != null) 'detail': detail,
    };
  }

  void _retireQuestion70(String id) {
    place69.remove('prompt:$id');
    place69.removeWhere((_, row) => row is Json && row['scenario'] == id);
    // Keep just the retired ID. A delayed request cannot recreate a round
    // that has been deleted and attach a stale answer to a new question.
    place69['retired:$id'] = true;
  }

  String _ballot81(String scenario) => 'ballot:$viewer:$scenario';

  /// Totals only, and the reader's own choice. Never a list of voters.
  Json? _ballots81(String scenario, Json? question) {
    final counts = [0, 0, 0, 0];
    int? mine;
    for (final entry in place69.entries) {
      final row = entry.value;
      if (!entry.key.startsWith('ballot:') ||
          row is! Json ||
          row['scenario'] != scenario ||
          row['asked'] != question?['created_at'] ||
          row['vote'] is! int) {
        continue;
      }
      counts[row['vote'] as int]++;
      if (row['actor'] == viewer) mine = row['vote'] as int;
    }
    return counts.every((n) => n == 0)
        ? null
        : {'counts': counts, 'mine': mine};
  }

  void _flagPlace70(Json input, String scenario, Json? question) {
    final id = _actionId(input['id'] ?? scenario);
    final reason = input['task'] == 'hide' ? 'hide' : input['reason'];
    if (input['task'] == 'report' &&
        !const {'abuse', 'privacy', 'spam'}.contains(reason)) {
      throw const CommunityError('gh_invalid');
    }
    String? author;
    if (question != null && scenario == id) {
      author = question['member'] as String;
    } else {
      // A guessed ID cannot report a vote, reveal whether it exists or hide
      // another participant's branch before the caller has answered.
      final rows = (placeView69()['rounds'] as Json)[scenario] as List<Json>?;
      for (final row in rows ?? const <Json>[]) {
        for (final visible in [row, ...row['comments'] as List<Json>]) {
          if (visible['id'] == id) author = visible['member'] as String;
        }
      }
    }
    if (author == null || author == viewer) {
      throw const CommunityError('gh_missing');
    }
    place69['flag:$viewer:$id'] = <String, dynamic>{
      'scenario': scenario,
      'actor': viewer,
      'ref': id,
      'reason': reason,
      'created_at': now(),
    };
  }

  Iterable<Json> _placeRows69(Map<String, Json> questions) sync* {
    _seedPlace69();
    for (final entry in place69.entries) {
      final row = entry.value;
      if (row is! Json ||
          row['id'] != entry.key ||
          !_actionUuid.hasMatch(entry.key) ||
          (!placeRounds69.containsKey(row['scenario']) &&
              !questions.containsKey(row['scenario'])) ||
          !members.containsKey(row['member'])) {
        continue;
      }
      final question = questions[row['scenario']];
      final host = question?['member'] as String?;
      if (host != null &&
          (blocked(host, row['member'] as String) ||
              row['asked'] != question?['created_at'] ||
              row['host'] != host ||
              (host == row['member'] && !row.containsKey('answer')))) {
        continue;
      }
      try {
        if (row.containsKey('answer')) {
          _actionId(row['answer']);
          if (row.containsKey('target')) _actionId(row['target']);
          if (placeComment69(row['body']) != row['body']) continue;
        } else {
          final v = row['vote'];
          if (v is! int ||
              v < 0 ||
              v >= (placeRounds69[row['scenario']]?.choices.length ?? 3) ||
              placeWords69(row['action'], row['why']) !=
                  (row['action'], row['why'])) {
            continue;
          }
        }
      } on CommunityError {
        continue;
      }
      yield row;
    }
  }

  /// A comment disappears with either the commenter's own decision or the
  /// answer they responded to. Rejoining never revives the earlier thread.
  void _dropPlace69(Set<String> ids) {
    final rows = place69.values.whereType<Json>();
    for (var level = 0; level < 2; level++) {
      for (final row in rows) {
        if ((ids.contains(row['answer']) || ids.contains(row['target'])) &&
            row['id'] is String) {
          ids.add(row['id'] as String);
        }
      }
    }
    place69.removeWhere(
      (key, row) =>
          ids.contains(key) ||
          (key.startsWith('flag:') && row is Json && ids.contains(row['ref'])),
    );
  }

  void erasePlace69(String member) {
    final owned = [
      for (final entry in place69.entries)
        if (entry.key.startsWith('prompt:') &&
            entry.value is Json &&
            (entry.value as Json)['member'] == member)
          entry.key.substring('prompt:'.length),
    ];
    for (final id in owned) {
      _retireQuestion70(id);
    }
    place69.removeWhere(
      (key, row) =>
          (key.startsWith('flag:') || key.startsWith('ballot:')) &&
          row is Json &&
          row['actor'] == member,
    );
    _dropPlace69({
      for (final row in place69.values.whereType<Json>())
        if (row['member'] == member && row['id'] is String) row['id'] as String,
    });
  }

  void placeAction69(Json input) {
    final scenario = input['scenario'];
    if (!members.containsKey(viewer) ||
        (input.containsKey('viewer') && input['viewer'] != viewer)) {
      throw const CommunityError('gh_session');
    }
    final task = input['task'];
    if (task == 'create') {
      _createQuestion70(input);
      return;
    }
    final questions = _questions70();
    final question = questions[scenario];
    if (scenario is! String ||
        (!placeRounds69.containsKey(scenario) && question == null)) {
      throw const CommunityError('gh_missing');
    }
    final host = question?['member'] as String?;
    if (task == 'delete') {
      if (host != viewer) throw const CommunityError('gh_forbidden');
      _retireQuestion70(scenario);
      return;
    }
    if (task == 'hide' || task == 'report') {
      _flagPlace70(input, scenario, question);
      return;
    }
    final mine = _placeRows69(
      questions,
    ).where((r) => r['scenario'] == scenario && r['member'] == viewer).toList();
    if (task == 'result93') {
      final answer = mine
          .where((r) => r['answer'] == null && r['id'] == input['id'])
          .firstOrNull;
      if (question == null ||
          answer == null ||
          (place69['prompt:$scenario'] as Json?)?['return70'] != null) {
        throw const CommunityError('gh_missing');
      }
      final row = place69[answer['id']] as Json;
      if (_actionEnabled(input)) {
        row.remove('quietResult93');
      } else {
        row['quietResult93'] = true;
      }
      return;
    }
    if (task == 'second' || task == 'withdrawSecond') {
      _second71(input, scenario, question, mine);
      return;
    }
    final answered = mine.any((r) => r['answer'] == null);
    if (task == 'withdraw') {
      final id = _actionId(input['id']);
      if (!mine.any((r) => r['id'] == id)) {
        throw const CommunityError('gh_missing');
      }
      _dropPlace69({
        id,
        if ((place69[id] as Json)['answer'] == null)
          ...mine.map((r) => r['id'] as String),
      });
      return;
    }

    final quiet = _ballots81(scenario, question)?['mine'] as int?;
    if (task == 'unvote') {
      if (quiet == null) throw const CommunityError('gh_missing');
      place69.remove(_ballot81(scenario));
      return;
    }
    guardSafety67('publish');
    int checkedVote() {
      if (host == viewer) throw const CommunityError('gh_forbidden');
      final vote = input['vote'];
      if (vote is! int ||
          vote < 0 ||
          vote >= (placeRounds69[scenario]?.choices.length ?? 3)) {
        throw const CommunityError('gh_invalid');
      }
      return vote;
    }

    if (task == 'vote') {
      final vote = checkedVote();
      if (answered || quiet != null) throw const CommunityError('gh_answered');
      place69[_ballot81(scenario)] = <String, dynamic>{
        'actor': viewer,
        'scenario': scenario,
        'vote': vote,
        if (question != null) 'asked': question['created_at'],
      };
      return;
    }
    final id = uuid();
    final row = <String, dynamic>{
      'id': id,
      'member': viewer,
      'scenario': scenario,
      if (question != null) ...{
        'asked': question['created_at'],
        'host': question['member'],
      },
    };
    if (task == 'answer') {
      final vote = checkedVote();
      if (host != null) guardReply69(host);
      if (answered || quiet != null && quiet != vote) {
        throw const CommunityError('gh_answered');
      }
      final (action, why) = placeWords69(input['action'], input['why']);
      place69[id] = <String, dynamic>{
        ...row,
        'vote': vote,
        'action': action,
        'why': why,
        'created_at': now(),
      };
      place69.remove(_ballot81(scenario));
      return;
    }
    if (task != 'comment') throw const CommunityError('gh_invalid');
    if (!answered && host != viewer) throw const CommunityError('gh_missing');
    final root = _actionId(input['answer']);
    final target = input['target'] == null ? null : _actionId(input['target']);
    final responses = (placeView69()['rounds'] as Json)[scenario] as List<Json>;
    final answer = responses.where((r) => r['id'] == root).firstOrNull;
    if (answer == null) throw const CommunityError('gh_missing');
    final parent = target == null
        ? answer
        : (answer['comments'] as List<Json>)
              .where((r) => r['id'] == target && r['target'] == null)
              .firstOrNull;
    if (parent == null || parent['member'] == viewer) {
      throw const CommunityError('gh_missing');
    }
    guardReply69(parent['member'] as String);
    if (mine.any((r) => r['answer'] == root && r['target'] == target)) {
      throw const CommunityError('gh_answered');
    }
    final text = placeComment69(input['body']);
    place69[id] = <String, dynamic>{
      ...row,
      'answer': root,
      'body': text,
      'created_at': now(),
      if (target != null) 'target': target,
    };
  }

  Json placeView69() {
    final rounds = <String, dynamic>{};
    final details = <String, dynamic>{};
    final ballots = <String, dynamic>{};
    final questions = _questions70();
    final answered = <String>[];
    final prompts = questions.values.toList()
      ..sort(
        (a, b) =>
            (b['created_at'] as String).compareTo(a['created_at'] as String),
      );
    final rows = _placeRows69(
      questions,
    ).where((r) => !blocked(viewer, r['member'] as String)).toList();
    for (final round in [...placeRounds69.keys, ...questions.keys]) {
      final host = questions[round]?['member'] as String?;
      final participants = <String, Json>{};
      for (final r in rows) {
        if (r['scenario'] == round && r['answer'] == null) {
          participants.putIfAbsent(r['member'] as String, () => r);
        }
      }
      final quiet = _ballots81(round, questions[round]);
      if (participants.containsKey(viewer) || quiet?['mine'] != null) {
        answered.add(round);
      } else if (host != viewer) {
        continue;
      }
      if (quiet != null) ballots[round] = quiet;
      final shown = <Json>[];
      for (final answer in participants.values) {
        final owner = answer['member'] as String;
        if (_hidden70(viewer, answer['id'] as String)) continue;
        final comments = <Json>[];
        for (final r in rows) {
          final actor = r['member'] as String;
          if (r['scenario'] != round ||
              r['answer'] != answer['id'] ||
              _hidden70(viewer, r['id'] as String) ||
              (host != actor && !participants.containsKey(actor)) ||
              blocked(actor, owner)) {
            continue;
          }
          if (r['target'] != null) {
            final to = comments
                .where((p) => p['id'] == r['target'] && p['target'] == null)
                .firstOrNull;
            if (to == null || blocked(actor, to['member'] as String)) continue;
          }
          comments.add({
            if (r['created_at'] is String) 'created_at': r['created_at'],
            for (final name in ['id', 'member', 'body', 'target'])
              name: r[name],
          });
        }
        shown.add({
          for (final name in ['id', 'member', 'action', 'why', 'vote'])
            name: answer[name],
          if (answer['created_at'] is String)
            'created_at': answer['created_at'],
          if (answer['sample'] == true) 'sample': true,
          if (owner == viewer &&
              (place69[answer['id']] as Json?)?['quietResult93'] == true)
            'quietResult93': true,
          'comments': comments,
        });
      }
      _project71(
        details,
        round,
        questions[round],
        shown,
        chose: quiet?['mine'] != null,
      );
      rounds[round] = shown;
    }
    return {
      'answered': answered,
      'rounds': rounds,
      if (details.isNotEmpty) 'details71': details,
      if (ballots.isNotEmpty) 'ballots81': ballots,
      if (prompts.isNotEmpty) 'prompts': prompts,
    };
  }
}
