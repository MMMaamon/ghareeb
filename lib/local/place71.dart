part of 'world.dart';

const placeDetails71 = {
  ...officialDetails75,
  'friend': 'صاحبك كان بيدافع عنك، بس حكى سرّ يخصّك عشان يبرّر موقفك.',
  'work':
      'زميلك بعتلك إنه مش عايز اسمه يتقال دلوقتي، لأن الفكرة لسه تحت التجربة.',
  'trust':
      'صاحب الصورة بعتلك على الخاص وقال إنه مش عايز حد يجيب سيرته تاني في الجروب.',
  'street': 'حد وراك بيقول إنه راكب نفس القطر، ولو اتأخر دقيقة كمان مش هيلحقه.',
};

// The original examples are immutable fictional stories, including in
// previous saves. Never manufacture a continuation for a user-written reply.
const _examples71 = {
  ('friend', 2, 0): (1, 'هفهم منه مين سمع السر قبل ما نتحرك، عشان أعرف أتصرف.'),
  ('friend', 3, 3): (
    3,
    'لسه محتاج أهدى، ومش هقدر أتكلم في سرّي وإحنا مستعجلين.',
  ),
  ('work', 1, 0): (
    3,
    'هقول إن الفكرة مش بتاعتي لوحدي وأسيب له اختيار وقت الإعلان.',
  ),
  ('work', 3, 1): (1, 'هسأله لو ينفع أشكر الفريق ككل من غير ما أحرجه.'),
  ('trust', 2, 2): (2, 'هسمعه على الخاص وأسأله لو أكلّم مسؤول الجروب يمسحها.'),
  ('trust', 3, 0): (
    1,
    'هطلب من اللي نشرها يمسحها من غير ما أفتح الموضوع قدامهم تاني.',
  ),
  ('street', 1, 0): (
    1,
    'مش عايز أختار مين يستاهل يلحق القطر وأتسبب في تأخير التاني.',
  ),
  ('street', 2, 3): (3, 'هشوف الشباك التاني للاتنين، كل واحد فيهم وقته مهم.'),
};

String? placeDetail71(Object? raw, String prompt, List<String> choices) {
  if (raw == null || (raw is String && raw.trim().isEmpty)) return null;
  final detail = _postText(raw);
  if (detail.runes.length < 12 ||
      detail.runes.length > 240 ||
      detail == prompt ||
      choices.contains(detail)) {
    throw const CommunityError('gh_invalid');
  }
  _postText([prompt, ...choices, detail].join(' '));
  return detail;
}

String placeReason71(Object? raw, Json first) {
  final reason = placeComment69(raw);
  _postText("${first['action']} ${first['why']} $reason");
  return reason;
}

extension LocalPlace71 on LocalWorld {
  String? _detail71(String scenario, Json? question) {
    if (question == null) return placeDetails71[scenario];
    final saved = place69['prompt:$scenario'];
    if (saved is! Json) return null;
    try {
      return placeDetail71(
        saved['detail'],
        question['prompt'] as String,
        (question['choices'] as List).cast<String>(),
      );
    } on CommunityError {
      // A damaged extension cannot take an otherwise valid round offline.
      return null;
    }
  }

  Json? _readSecond71(String scenario, Json first, String detail) {
    if (first['sample'] == true) {
      final sample =
          _examples71[(
            scenario,
            examples.indexOf(first['member'] as String),
            first['vote'] as int,
          )];
      if (sample == null) return null;
      return {'vote': sample.$1, 'why': sample.$2};
    }
    final saved = first['second71'];
    if (saved is! Json ||
        saved['answer'] != first['id'] ||
        saved['member'] != first['member'] ||
        saved['scenario'] != scenario ||
        saved['detail'] != detail) {
      return null;
    }
    final date = saved['created_at'];
    final vote = saved['vote'];
    if (date is! String ||
        DateTime.tryParse(date) == null ||
        vote is! int ||
        vote < 0 ||
        vote >= (placeRounds69[scenario]?.choices.length ?? 3)) {
      return null;
    }
    try {
      return {
        'created_at': date,
        'vote': vote,
        'why': placeReason71(saved['why'], first),
      };
    } on CommunityError {
      return null;
    }
  }

  void _second71(Json input, String scenario, Json? question, List<Json> mine) {
    final answer = _actionId(input['answer']);
    final first = mine
        .where((r) => r['id'] == answer && r['answer'] == null)
        .firstOrNull;
    final detail = _detail71(scenario, question);
    if (first == null ||
        detail == null ||
        first['sample'] == true ||
        _hidden70(viewer, answer) ||
        question?['member'] == viewer) {
      throw const CommunityError('gh_missing');
    }
    final previous = _readSecond71(scenario, first, detail);
    if (input['task'] == 'withdrawSecond') {
      if (previous == null || previous['created_at'] != input['created_at']) {
        throw const CommunityError('gh_missing');
      }
      first.remove('second71');
      return;
    }
    guardSafety67('publish');
    if (question != null) guardReply69(question['member'] as String);
    if (previous != null) throw const CommunityError('gh_answered');
    final vote = input['vote'];
    if (vote is! int ||
        vote < 0 ||
        vote >= (placeRounds69[scenario]?.choices.length ?? 3)) {
      throw const CommunityError('gh_invalid');
    }
    first['second71'] = <String, dynamic>{
      'answer': answer,
      'scenario': scenario,
      'member': viewer,
      'detail': detail,
      'vote': vote,
      'why': placeReason71(input['why'], first),
      'created_at': now(),
    };
  }

  /// Operate only on the already-filtered public answers for this exact
  /// round. Muting/withdrawal/blocking cannot leave an orphaned comparison.
  void _project71(
    Json details,
    String scenario,
    Json? question,
    List<Json> shown, {
    bool chose = false,
  }) {
    final host = question?['member'] == viewer;
    final mine = shown.where((r) => r['member'] == viewer).firstOrNull;
    if (!host && !chose && mine == null) return;
    final detail = _detail71(scenario, question);
    if (detail == null) return;
    details[scenario] = detail;
    Json? second(Json row) {
      final first = place69[row['id']];
      return first is Json ? _readSecond71(scenario, first, detail) : null;
    }

    if (!host && (mine == null || second(mine) == null)) return;
    for (final row in shown) {
      final result = second(row);
      if (result != null) row['second71'] = result;
    }
  }
}
